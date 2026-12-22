import PhotosUI
import SwiftUI
import UIKit

struct CardEditorSheet: View {
    let existingCard: FolioCard?
    var initialImport: PendingSharedImport? = nil
    var onSave: (FolioCard) -> Void
    var onDelete: ((FolioCard) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var appearanceManager = FolioAppearanceManager.shared

    @State private var category: CardCategory
    @State private var status: CardStatus
    @State private var theme: CardTheme
    @State private var isFavorite: Bool
    @State private var notes: String

    // Gift Card fields
    @State private var brandName: String
    @State private var regionLabel: String
    @State private var currencyCode: String
    @State private var amountText: String
    @State private var remainingText: String
    @State private var redeemCode: String
    @State private var purchaseChannel: String
    @State private var purchaseDate: Date
    @State private var revealRedeemCode = false

    // Train Ticket fields
    @State private var passengerName: String
    @State private var trainNumber: String
    @State private var departureStation: String
    @State private var departureCode: String
    @State private var arrivalStation: String
    @State private var arrivalCode: String
    @State private var departureTime: Date
    @State private var arrivalTime: Date
    @State private var carriage: String
    @State private var seatNumber: String
    @State private var seatClass: String
    @State private var gate: String
    @State private var priceText: String
    @State private var orderNumber: String
    @State private var hasPostmark: Bool

    @State private var showDeleteConfirm = false

    // Vision OCR import state
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var isRecognizing = false
    @State private var ocrStatusMessage: String? = nil
    @State private var ocrIsError = false
    @State private var lastRawOCRText: String = ""
    @State private var showRawOCRText = false

    private let regionOptions: [String] = GiftCardCurrencyOption.all.map(\.defaultRegion)
    private let currencyOptions: [GiftCardCurrencyOption] = GiftCardCurrencyOption.all
    private let seatClassOptions = [
        "二等座", "一等座", "商务座", "软卧", "硬卧", "硬座", "无座",
        "新空调软卧", "新空调硬卧", "新空调硬座", "动卧"
    ]

    private var giftThemes: [CardTheme] {
        [
            .auroraMist,
            .solarRose,
            .graphiteGlass,
            .midnightTitanium,
            .bordeauxVelvet,
            .titianLeather,
            .capriRailway,
            .ebonySage
        ]
    }

    private var ticketThemes: [CardTheme] {
        [.railwayBlue, .railwaySunset]
    }

    init(
        existingCard: FolioCard? = nil,
        initialCategory: CardCategory? = nil,
        initialImport: PendingSharedImport? = nil,
        onSave: @escaping (FolioCard) -> Void,
        onDelete: ((FolioCard) -> Void)? = nil
    ) {
        self.existingCard = existingCard
        self.initialImport = initialImport
        self.onSave = onSave
        self.onDelete = onDelete

        let cat = existingCard?.category ?? initialCategory ?? .giftCard
        _category = State(initialValue: cat)
        _status = State(initialValue: existingCard?.status ?? .active)
        _theme = State(initialValue: existingCard?.theme ?? (cat == .giftCard ? .auroraMist : .railwayBlue))
        _isFavorite = State(initialValue: existingCard?.isFavorite ?? false)
        _notes = State(initialValue: existingCard?.notes ?? "")

        if case .giftCard(let p) = existingCard?.payload {
            _brandName = State(initialValue: p.brandName)
            _regionLabel = State(initialValue: p.regionLabel)
            _currencyCode = State(initialValue: p.currencyCode)
            _amountText = State(initialValue: NSDecimalNumber(decimal: p.amount).stringValue)
            _remainingText = State(initialValue: NSDecimalNumber(decimal: p.remainingAmount).stringValue)
            _redeemCode = State(initialValue: p.redeemCode)
            _purchaseChannel = State(initialValue: p.purchaseChannel)
            _purchaseDate = State(initialValue: p.purchaseDate)
        } else {
            _brandName = State(initialValue: "Apple")
            _regionLabel = State(initialValue: "中国大陆")
            _currencyCode = State(initialValue: "CNY")
            _amountText = State(initialValue: "500")
            _remainingText = State(initialValue: "500")
            _redeemCode = State(initialValue: "")
            _purchaseChannel = State(initialValue: "")
            _purchaseDate = State(initialValue: Date())
        }

        if case .trainTicket(let p) = existingCard?.payload {
            _passengerName = State(initialValue: p.passengerName)
            _trainNumber = State(initialValue: p.trainNumber)
            _departureStation = State(initialValue: p.departureStation)
            _departureCode = State(initialValue: p.departureCode)
            _arrivalStation = State(initialValue: p.arrivalStation)
            _arrivalCode = State(initialValue: p.arrivalCode)
            _departureTime = State(initialValue: p.departureTime)
            _arrivalTime = State(initialValue: p.arrivalTime)
            _carriage = State(initialValue: p.carriage)
            _seatNumber = State(initialValue: p.seatNumber)
            _seatClass = State(initialValue: p.seatClass)
            _gate = State(initialValue: p.gate)
            _priceText = State(initialValue: NSDecimalNumber(decimal: p.price).stringValue)
            _orderNumber = State(initialValue: p.orderNumber)
            _hasPostmark = State(initialValue: p.hasPostmark)
        } else {
            let now = Date()
            _passengerName = State(initialValue: "")
            _trainNumber = State(initialValue: "G")
            _departureStation = State(initialValue: "")
            _departureCode = State(initialValue: "")
            _arrivalStation = State(initialValue: "")
            _arrivalCode = State(initialValue: "")
            _departureTime = State(initialValue: now.addingTimeInterval(3600 * 24))
            _arrivalTime = State(initialValue: now.addingTimeInterval(3600 * 28))
            _carriage = State(initialValue: "")
            _seatNumber = State(initialValue: "")
            _seatClass = State(initialValue: "二等座")
            _gate = State(initialValue: "")
            _priceText = State(initialValue: "")
            _orderNumber = State(initialValue: "")
            _hasPostmark = State(initialValue: false)
        }
    }

    private var previewCard: FolioCard {
        buildCard(id: existingCard?.id ?? UUID())
    }

    private var canSave: Bool {
        switch category {
        case .giftCard:
            return !brandName.trimmingCharacters(in: .whitespaces).isEmpty
                && parseDecimal(amountText) > 0
                && !redeemCode.trimmingCharacters(in: .whitespaces).isEmpty
        case .trainTicket:
            return !trainNumber.trimmingCharacters(in: .whitespaces).isEmpty
                && !departureStation.trimmingCharacters(in: .whitespaces).isEmpty
                && !arrivalStation.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                // Live Card Preview
                Section {
                    CardFrontRouterView(card: previewCard, isCompact: false)
                        .padding(.vertical, 6)
                        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                        .listRowBackground(Color.clear)
                }

                // Smart Offline OCR Import
                Section {
                    HStack(spacing: 10) {
                        PhotosPicker(
                            selection: $selectedPhotoItem,
                            matching: .images,
                            photoLibrary: .shared()
                        ) {
                            HStack(spacing: 6) {
                                if isRecognizing {
                                    ProgressView()
                                        .controlSize(.small)
                                } else {
                                    Image(systemName: "text.viewfinder")
                                }
                                Text(isRecognizing ? "识别中…" : "相册截图 OCR")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(Color.accentColor)
                        }
                        .buttonStyle(.plain)
                        .disabled(isRecognizing)

                        Button {
                            pasteAndParse()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "doc.on.clipboard")
                                Text("粘贴文本解析")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)
                        .disabled(isRecognizing)
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))

                    if let ocrStatusMessage {
                        HStack(spacing: 6) {
                            Image(systemName: ocrIsError ? "exclamationmark.triangle.fill" : "sparkles")
                                .font(.system(size: 12))
                            Text(ocrStatusMessage)
                                .font(.system(size: 12, weight: .medium))
                            Spacer()
                            if !lastRawOCRText.isEmpty {
                                Button(showRawOCRText ? "隐藏原文" : "查看原文") {
                                    showRawOCRText.toggle()
                                }
                                .font(.system(size: 11, weight: .semibold))
                            }
                        }
                        .foregroundStyle(ocrIsError ? Color.orange : Color.green.opacity(0.92))
                    }

                    if showRawOCRText && !lastRawOCRText.isEmpty {
                        Text(lastRawOCRText)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                } header: {
                    Text("端侧离线智能识别（Vision）")
                } footer: {
                    Text("图片与文字均在设备本地识别，不会上传至任何服务器。")
                }

                // Category & Theme
                Section("卡片类型与外观") {
                    if existingCard == nil {
                        Picker("类型", selection: $category) {
                            ForEach(CardCategory.allCases) { item in
                                Label(item.displayName, systemImage: item.systemImage)
                                    .tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: category) { _, newValue in
                            withAnimation(FolioMotion.deckSpring) {
                                theme = newValue == .giftCard ? .auroraMist : .railwayBlue
                            }
                        }
                    }

                    // Theme Swatches
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("卡面主题")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(theme.displayName)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.primary)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(category == .giftCard ? giftThemes : ticketThemes, id: \.rawValue) { item in
                                    let isSelected = theme == item
                                    Button {
                                        HapticManager.cardTap()
                                        withAnimation(FolioMotion.deckSpring) {
                                            theme = item
                                        }
                                    } label: {
                                        ZStack {
                                            Circle()
                                                .fill(
                                                    LinearGradient(
                                                        colors: item.gradientColors,
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    )
                                                )
                                                .frame(width: 30, height: 30)
                                                .overlay(
                                                    Circle()
                                                        .strokeBorder(
                                                            isSelected ? Color.primary : Color.primary.opacity(0.18),
                                                            lineWidth: isSelected ? 2.4 : 0.9
                                                        )
                                                )

                                            if !item.isLightSurface && item.foregroundTint != .white {
                                                Circle()
                                                    .fill(item.foregroundTint)
                                                    .frame(width: 7, height: 7)
                                            }
                                        }
                                        .scaleEffect(isSelected ? 1.10 : 1.0)
                                        .padding(.vertical, 3)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(item.displayName)
                                }
                            }
                            .padding(.horizontal, 2)
                        }
                    }

                    Picker("状态", selection: $status) {
                        ForEach(CardStatus.allCases) { item in
                            Text(item.displayName).tag(item)
                        }
                    }

                    Toggle("标星收藏", isOn: $isFavorite)
                }

                // Type-specific fields
                if category == .giftCard {
                    giftCardSections
                } else {
                    trainTicketSections
                }

                // Notes
                Section("备注") {
                    TextField("补充说明、用途或旅行记忆...", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }

                // Delete action in edit mode
                if let existingCard, onDelete != nil {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            HStack {
                                Spacer()
                                Label("删除这张卡片", systemImage: "trash")
                                Spacer()
                            }
                        }
                        .confirmationDialog(
                            "将「\(existingCard.title)」移入废纸篓？",
                            isPresented: $showDeleteConfirm,
                            titleVisibility: .visible
                        ) {
                            Button("移入废纸篓", role: .destructive) {
                                HapticManager.stampImpact()
                                onDelete?(existingCard)
                                dismiss()
                            }
                            Button("取消", role: .cancel) {}
                        } message: {
                            Text("卡片将在废纸篓保留 30 天，期间随时可以恢复。")
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(existingCard == nil ? "添加卡片" : "编辑卡片")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await recognizeSelectedPhoto(newItem)
                }
            }
            .task {
                if let initialImport {
                    await processInitialImport(initialImport)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
        }
        .preferredColorScheme(appearanceManager.effectiveColorScheme)
    }

    @ViewBuilder
    private var giftCardSections: some View {
        Section("礼品卡信息") {
            TextField("品牌（如 Apple）", text: $brandName)

            Picker("地区", selection: $regionLabel) {
                ForEach(regionOptions, id: \.self) { region in
                    Text(region).tag(region)
                }
            }
            .onChange(of: regionLabel) { _, newRegion in
                if let matchedCurrency = GiftCardCurrencyOption.defaultCurrency(for: newRegion) {
                    currencyCode = matchedCurrency
                }
            }

            Picker("币种", selection: $currencyCode) {
                ForEach(currencyOptions) { option in
                    Text(option.displayLabel).tag(option.code)
                }
            }

            HStack {
                Text("面值")
                Spacer()
                TextField("500", text: $amountText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 120)
            }

            HStack {
                Text("剩余余额")
                Spacer()
                TextField("留空同面值", text: $remainingText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 120)
            }
        }

        Section {
            HStack {
                if revealRedeemCode {
                    TextField("卡号 / 兑换码（必填）", text: $redeemCode)
                        .font(.system(.body, design: .monospaced))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                } else {
                    SecureField("卡号 / 兑换码（必填）", text: $redeemCode)
                        .font(.system(.body, design: .monospaced))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }
                Button {
                    revealRedeemCode.toggle()
                } label: {
                    Image(systemName: revealRedeemCode ? "eye.slash" : "eye")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            TextField("购买渠道（如天猫官方店）", text: $purchaseChannel)
            DatePicker("购买日期", selection: $purchaseDate, displayedComponents: .date)
        } header: {
            Text("兑换码与来源")
        } footer: {
            Text("兑换码仅存储在您的设备本地。")
        }
    }

    @ViewBuilder
    private var trainTicketSections: some View {
        Section("车次与站点") {
            TextField("车次（如 G12）", text: $trainNumber)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()

            HStack {
                TextField("出发站（如 上海虹桥）", text: $departureStation)
                Divider()
                TextField("站码 SHA", text: $departureCode)
                    .textInputAutocapitalization(.characters)
                    .frame(width: 84)
            }

            HStack {
                TextField("到达站（如 北京南）", text: $arrivalStation)
                Divider()
                TextField("站码 BJP", text: $arrivalCode)
                    .textInputAutocapitalization(.characters)
                    .frame(width: 84)
            }

            DatePicker("出发时间", selection: $departureTime)
            DatePicker("到达时间", selection: $arrivalTime)
        }

        Section("席位与票务") {
            TextField("乘车人（显示时默认脱敏）", text: $passengerName)

            HStack {
                TextField("车厢（如 05车）", text: $carriage)
                Divider()
                TextField("座位（如 08F号）", text: $seatNumber)
            }

            Picker("席别", selection: $seatClass) {
                ForEach(seatClassOptions, id: \.self) { option in
                    Text(option).tag(option)
                }
            }

            HStack {
                TextField("检票口（如 12A）", text: $gate)
                    .textInputAutocapitalization(.characters)
                Divider()
                TextField("票价", text: $priceText)
                    .keyboardType(.decimalPad)
                    .frame(width: 96)
            }

            TextField("订单号（选填）", text: $orderNumber)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()

            Toggle("加盖到达纪念邮戳", isOn: $hasPostmark)
        }
    }

    private func parseDecimal(_ raw: String) -> Decimal {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return Decimal(string: cleaned) ?? 0
    }

    private func buildCard(id: UUID) -> FolioCard {
        switch category {
        case .giftCard:
            let amount = parseDecimal(amountText)
            let remainingRaw = remainingText.trimmingCharacters(in: .whitespaces)
            let remaining = remainingRaw.isEmpty ? amount : parseDecimal(remainingRaw)
            let brand = brandName.trimmingCharacters(in: .whitespaces).isEmpty ? "Apple" : brandName.trimmingCharacters(in: .whitespaces)
            let code = redeemCode.trimmingCharacters(in: .whitespaces)
            let channel = purchaseChannel.trimmingCharacters(in: .whitespaces)

            let payload = GiftCardPayload(
                brandName: brand,
                amount: amount,
                remainingAmount: status == .used ? 0 : remaining,
                currencyCode: currencyCode,
                regionLabel: regionLabel,
                redeemCode: code.isEmpty ? "XXXX-XXXX-XXXX-XXXX" : code,
                purchaseChannel: channel.isEmpty ? "未填写渠道" : channel,
                purchaseDate: purchaseDate
            )
            return FolioCard(
                id: id,
                category: .giftCard,
                title: "\(brand) Gift Card",
                subtitle: "\(regionLabel) · \(channel.isEmpty ? "礼品卡" : channel)",
                status: status,
                theme: theme,
                issuedDate: purchaseDate,
                redeemedDate: status == .used ? (existingCard?.redeemedDate ?? Date()) : nil,
                isFavorite: isFavorite,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                payload: .giftCard(payload)
            )

        case .trainTicket:
            let dep = departureStation.trimmingCharacters(in: .whitespaces).isEmpty ? "出发站" : departureStation.trimmingCharacters(in: .whitespaces)
            let arr = arrivalStation.trimmingCharacters(in: .whitespaces).isEmpty ? "到达站" : arrivalStation.trimmingCharacters(in: .whitespaces)
            let train = trainNumber.trimmingCharacters(in: .whitespaces).isEmpty ? "G--" : trainNumber.trimmingCharacters(in: .whitespaces).uppercased()

            let payload = TrainTicketPayload(
                passengerName: passengerName.trimmingCharacters(in: .whitespaces).isEmpty ? "旅客" : passengerName.trimmingCharacters(in: .whitespaces),
                trainNumber: train,
                departureStation: dep,
                departureCode: departureCode.trimmingCharacters(in: .whitespaces).uppercased(),
                arrivalStation: arr,
                arrivalCode: arrivalCode.trimmingCharacters(in: .whitespaces).uppercased(),
                departureTime: departureTime,
                arrivalTime: arrivalTime,
                carriage: carriage.trimmingCharacters(in: .whitespaces).isEmpty ? "--车" : carriage.trimmingCharacters(in: .whitespaces),
                seatNumber: seatNumber.trimmingCharacters(in: .whitespaces).isEmpty ? "--号" : seatNumber.trimmingCharacters(in: .whitespaces),
                seatClass: seatClass,
                gate: gate.trimmingCharacters(in: .whitespaces).isEmpty ? "--" : gate.trimmingCharacters(in: .whitespaces).uppercased(),
                price: parseDecimal(priceText),
                orderNumber: orderNumber.trimmingCharacters(in: .whitespaces).uppercased(),
                hasPostmark: hasPostmark
            )
            return FolioCard(
                id: id,
                category: .trainTicket,
                title: "\(dep) → \(arr)",
                subtitle: "\(train) · \(seatClass)",
                status: status,
                theme: theme,
                issuedDate: departureTime,
                redeemedDate: status == .used ? (existingCard?.redeemedDate ?? Date()) : nil,
                isFavorite: isFavorite,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                payload: .trainTicket(payload)
            )
        }
    }

    private func save() {
        let card = buildCard(id: existingCard?.id ?? UUID())
        HapticManager.success()
        onSave(card)
        dismiss()
    }

    private func processInitialImport(_ item: PendingSharedImport) async {
        if let imageData = item.imageData {
            isRecognizing = true
            ocrStatusMessage = nil
            ocrIsError = false
            defer { isRecognizing = false }
            do {
                let text = try await FolioOCRService.recognizeText(from: imageData)
                applyParsedText(text)
            } catch {
                ocrIsError = true
                ocrStatusMessage = error.localizedDescription
            }
        } else if let text = item.text, !text.isEmpty {
            applyParsedText(text)
        }
    }

    private func recognizeSelectedPhoto(_ item: PhotosPickerItem) async {
        isRecognizing = true
        ocrStatusMessage = nil
        ocrIsError = false
        defer {
            isRecognizing = false
            selectedPhotoItem = nil
        }

        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw FolioOCRError.invalidImage
            }
            let text = try await FolioOCRService.recognizeText(from: data)
            applyParsedText(text)
        } catch {
            ocrIsError = true
            ocrStatusMessage = error.localizedDescription
        }
    }

    private func pasteAndParse() {
        guard let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            ocrIsError = true
            ocrStatusMessage = "剪贴板为空，请先复制礼品卡或 12306 行程文本。"
            return
        }
        applyParsedText(text)
    }

    private func applyParsedText(_ rawText: String) {
        lastRawOCRText = rawText
        let draft = CardTextParser.parse(rawText, preferredCategory: category)

        withAnimation(FolioMotion.deckSpring) {
            if existingCard == nil && category != draft.suggestedCategory {
                category = draft.suggestedCategory
                theme = draft.suggestedCategory == .giftCard ? .auroraMist : .railwayBlue
            }

            switch draft.suggestedCategory {
            case .giftCard:
                if let code = draft.redeemCode {
                    redeemCode = code
                    revealRedeemCode = true
                }
                if let amount = draft.amount {
                    let value = NSDecimalNumber(decimal: amount).stringValue
                    amountText = value
                    remainingText = value
                }
                if let currency = draft.currencyCode {
                    currencyCode = currency
                }
                if let region = draft.regionLabel {
                    regionLabel = region
                }
                if let channel = draft.purchaseChannel {
                    purchaseChannel = channel
                }

            case .trainTicket:
                if let train = draft.trainNumber { trainNumber = train }
                if let dep = draft.departureStation { departureStation = dep }
                if let arr = draft.arrivalStation { arrivalStation = arr }
                if let dt = draft.departureTime {
                    departureTime = dt
                    arrivalTime = draft.arrivalTime ?? dt.addingTimeInterval(3600 * 3)
                }
                if let c = draft.carriage { carriage = c }
                if let s = draft.seatNumber { seatNumber = s }
                if let sc = draft.seatClass { seatClass = sc }
                if let g = draft.gate { gate = g }
                if let p = draft.price {
                    priceText = NSDecimalNumber(decimal: p).stringValue
                }
                if let order = draft.orderNumber { orderNumber = order }
                if let name = draft.passengerName { passengerName = name }
            }
        }

        if draft.detectedFields.isEmpty {
            ocrIsError = true
            ocrStatusMessage = "已读取文字，但未匹配到关键字段，可点「查看原文」手动核对。"
        } else {
            ocrIsError = false
            ocrStatusMessage = "已自动填入：\(draft.detectedFields.joined(separator: "、"))"
            HapticManager.success()
        }
    }
}
