import PhotosUI
import SwiftUI
import UIKit

struct CardEditorSheet: View {
    let existingCard: FolioCard?
    var initialImport: PendingSharedImport? = nil
    var onSave: (FolioCard) -> Void
    var onBatchSave: (([FolioCard]) -> Void)? = nil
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

    // Movie Ticket fields
    @State private var movieTitle: String
    @State private var movieOriginalTitle: String
    @State private var cinemaName: String
    @State private var hallName: String
    @State private var movieSeatLabel: String
    @State private var movieShowtime: Date
    @State private var movieFormatLabel: String
    @State private var moviePriceText: String
    @State private var movieChannel: String
    @State private var movieTicketCode: String
    @State private var movieHasWatchedStamp: Bool
    @State private var movieIsStubTorn: Bool
    @State private var movieRating: Int

    @State private var showDeleteConfirm = false

    // Vision OCR import state
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var isRecognizing = false
    @State private var ocrStatusMessage: String? = nil
    @State private var ocrIsError = false
    @State private var lastRawOCRText: String = ""
    @State private var showRawOCRText = false
    @State private var detectedMovieCandidates: [ParsedCardDraft] = []
    @State private var selectedMovieCandidateIndex: Int = 0

    private let regionOptions: [String] = GiftCardCurrencyOption.all.map(\.defaultRegion)
    private let currencyOptions: [GiftCardCurrencyOption] = GiftCardCurrencyOption.all
    private let seatClassOptions = [
        "二等座", "一等座", "商务座", "软卧", "硬卧", "硬座", "无座",
        "新空调软卧", "新空调硬卧", "新空调硬座", "动卧"
    ]
    private let movieFormatQuickOptions = [
        "IMAX 2D · 原版", "CINITY 2D", "杜比影院", "3D 国语", "2D 修复版", "4DX"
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

    private var movieThemes: [CardTheme] {
        [.cinemaThermal, .cinemaBoxOfficePink, .cinemaAmber, .cinemaIMAX, .cinemaFestival]
    }

    private var activeThemes: [CardTheme] {
        switch category {
        case .giftCard: return giftThemes
        case .trainTicket: return ticketThemes
        case .movieTicket: return movieThemes
        }
    }

    private static func defaultTheme(for category: CardCategory) -> CardTheme {
        switch category {
        case .giftCard: return .auroraMist
        case .trainTicket: return .railwayBlue
        case .movieTicket: return .cinemaThermal
        }
    }

    init(
        existingCard: FolioCard? = nil,
        initialCategory: CardCategory? = nil,
        initialImport: PendingSharedImport? = nil,
        onSave: @escaping (FolioCard) -> Void,
        onBatchSave: (([FolioCard]) -> Void)? = nil,
        onDelete: ((FolioCard) -> Void)? = nil
    ) {
        self.existingCard = existingCard
        self.initialImport = initialImport
        self.onSave = onSave
        self.onBatchSave = onBatchSave
        self.onDelete = onDelete

        let cat = existingCard?.category ?? initialCategory ?? .giftCard
        _category = State(initialValue: cat)
        _status = State(initialValue: existingCard?.status ?? .active)
        _theme = State(initialValue: existingCard?.theme ?? Self.defaultTheme(for: cat))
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

        if case .movieTicket(let p) = existingCard?.payload {
            _movieTitle = State(initialValue: p.movieTitle)
            _movieOriginalTitle = State(initialValue: p.originalTitle)
            _cinemaName = State(initialValue: p.cinemaName)
            _hallName = State(initialValue: p.hallName)
            _movieSeatLabel = State(initialValue: p.seatLabel)
            _movieShowtime = State(initialValue: p.showtime)
            _movieFormatLabel = State(initialValue: p.formatLabel)
            _moviePriceText = State(initialValue: NSDecimalNumber(decimal: p.price).stringValue)
            _movieChannel = State(initialValue: p.channel)
            _movieTicketCode = State(initialValue: p.ticketCode)
            _movieHasWatchedStamp = State(initialValue: p.hasWatchedStamp)
            _movieIsStubTorn = State(initialValue: p.isStubTorn)
            _movieRating = State(initialValue: p.rating)
        } else {
            _movieTitle = State(initialValue: "")
            _movieOriginalTitle = State(initialValue: "")
            _cinemaName = State(initialValue: "")
            _hallName = State(initialValue: "")
            _movieSeatLabel = State(initialValue: "")
            _movieShowtime = State(initialValue: Date().addingTimeInterval(3600 * 3))
            _movieFormatLabel = State(initialValue: "IMAX 2D · 原版")
            _moviePriceText = State(initialValue: "")
            _movieChannel = State(initialValue: "淘票票")
            _movieTicketCode = State(initialValue: "")
            _movieHasWatchedStamp = State(initialValue: false)
            _movieIsStubTorn = State(initialValue: false)
            _movieRating = State(initialValue: 0)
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
        case .movieTicket:
            return !movieTitle.trimmingCharacters(in: .whitespaces).isEmpty
                && !cinemaName.trimmingCharacters(in: .whitespaces).isEmpty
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

                    if detectedMovieCandidates.count > 1 && category == .movieTicket {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(L10n.fmt("检测到 %lld 张电影票，点选切换", detectedMovieCandidates.count))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if existingCard == nil, onBatchSave != nil {
                                    Button {
                                        batchSaveDetectedMovies()
                                    } label: {
                                        Text(L10n.fmt("全部导入 %lld 张", detectedMovieCandidates.count))
                                            .font(.system(size: 11.5, weight: .bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(Color.accentColor, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(Array(detectedMovieCandidates.enumerated()), id: \.offset) { idx, candidate in
                                        let isSelected = idx == selectedMovieCandidateIndex
                                        Button {
                                            HapticManager.cardTap()
                                            selectedMovieCandidateIndex = idx
                                            ocrStatusMessage = "已识别 \(detectedMovieCandidates.count) 张电影票（当前：\(candidate.movieTitle ?? "第\(idx + 1)张")）"
                                            withAnimation(FolioMotion.deckSpring) {
                                                applyMovieDraftFields(candidate)
                                            }
                                        } label: {
                                            HStack(spacing: 5) {
                                                Text(candidate.movieTitle ?? L10n.fmt("影片 %lld", idx + 1))
                                                    .font(.system(size: 12.5, weight: .semibold))
                                                    .lineLimit(1)
                                                if let dt = candidate.showtime {
                                                    Text(shortMonthDay(dt))
                                                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                                        .opacity(0.75)
                                                }
                                            }
                                            .padding(.horizontal, 11)
                                            .padding(.vertical, 7)
                                            .background(
                                                isSelected ? Color.accentColor : Color.primary.opacity(0.08),
                                                in: Capsule()
                                            )
                                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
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
                                theme = Self.defaultTheme(for: newValue)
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
                                ForEach(activeThemes, id: \.rawValue) { item in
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
                switch category {
                case .giftCard:
                    giftCardSections
                case .trainTicket:
                    trainTicketSections
                case .movieTicket:
                    movieTicketSections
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
                    Button(existingCard == nil && category == .movieTicket ? "打印出票" : "保存") {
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

    @ViewBuilder
    private var movieTicketSections: some View {
        Section("影片与影院") {
            TextField("影片名称（如 沙丘2）", text: $movieTitle)
            TextField("外文副标题（选填，如 DUNE: PART TWO）", text: $movieOriginalTitle)
                .textInputAutocapitalization(.characters)
            TextField("影院名称（如 北京万达影城 · CBD店）", text: $cinemaName)

            VStack(alignment: .leading, spacing: 8) {
                TextField("制式与语言（如 IMAX 2D · 原版）", text: $movieFormatLabel)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(movieFormatQuickOptions, id: \.self) { opt in
                            Button {
                                HapticManager.cardTap()
                                movieFormatLabel = opt
                            } label: {
                                Text(opt)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(
                                        movieFormatLabel == opt ? Color.accentColor.opacity(0.20) : Color.primary.opacity(0.07),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(movieFormatLabel == opt ? Color.accentColor : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.vertical, 2)

            DatePicker("放映时间", selection: $movieShowtime)
        }

        Section("影厅、座位与票务") {
            HStack {
                TextField("影厅（如 3号激光IMAX厅）", text: $hallName)
                Divider()
                TextField("座位（如 07排 12座）", text: $movieSeatLabel)
            }

            HStack {
                TextField("购票渠道（淘票票 / 猫眼）", text: $movieChannel)
                Divider()
                TextField("票价", text: $moviePriceText)
                    .keyboardType(.decimalPad)
                    .frame(width: 96)
            }

            TextField("取票码 / 票号（选填，用于生成条码）", text: $movieTicketCode)
                .font(.system(.body, design: .monospaced))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()

            HStack {
                Text("观影星级")
                Spacer()
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { star in
                        Button {
                            HapticManager.cardTap()
                            movieRating = (movieRating == star) ? 0 : star
                        } label: {
                            Image(systemName: star <= movieRating ? "star.fill" : "star")
                                .font(.system(size: 16))
                                .foregroundStyle(star <= movieRating ? Color.orange : .secondary.opacity(0.45))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Toggle("加盖观影纪念印章", isOn: $movieHasWatchedStamp)
            Toggle("副券已检票撕离效果", isOn: $movieIsStubTorn)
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

        case .movieTicket:
            let titleTrimmed = movieTitle.trimmingCharacters(in: .whitespaces)
            let cinemaTrimmed = cinemaName.trimmingCharacters(in: .whitespaces)
            let hallTrimmed = hallName.trimmingCharacters(in: .whitespaces)
            let seatTrimmed = movieSeatLabel.trimmingCharacters(in: .whitespaces)
            let formatTrimmed = movieFormatLabel.trimmingCharacters(in: .whitespaces)

            let finalTitle = titleTrimmed.isEmpty ? "未命名影片" : titleTrimmed
            let finalCinema = cinemaTrimmed.isEmpty ? "影院名称" : cinemaTrimmed
            let finalFormat = formatTrimmed.isEmpty ? "2D" : formatTrimmed

            let payload = MovieTicketPayload(
                movieTitle: finalTitle,
                originalTitle: movieOriginalTitle.trimmingCharacters(in: .whitespaces),
                cinemaName: finalCinema,
                hallName: hallTrimmed.isEmpty ? "1号厅" : hallTrimmed,
                seatLabel: seatTrimmed.isEmpty ? "--排 --座" : seatTrimmed,
                showtime: movieShowtime,
                formatLabel: finalFormat,
                price: parseDecimal(moviePriceText),
                currencyCode: "CNY",
                channel: movieChannel.trimmingCharacters(in: .whitespaces),
                ticketCode: movieTicketCode.trimmingCharacters(in: .whitespaces).uppercased(),
                hasWatchedStamp: movieHasWatchedStamp,
                isStubTorn: movieIsStubTorn,
                rating: movieRating
            )
            return FolioCard(
                id: id,
                category: .movieTicket,
                title: finalTitle,
                subtitle: "\(finalCinema) · \(payload.primaryFormatBadge)",
                status: status,
                theme: theme,
                issuedDate: movieShowtime,
                redeemedDate: status == .used ? (existingCard?.redeemedDate ?? Date()) : nil,
                isFavorite: isFavorite,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                payload: .movieTicket(payload)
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
            ocrStatusMessage = "剪贴板为空，请先复制礼品卡、12306 行程或猫眼/淘票票取票文本。"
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
                theme = Self.defaultTheme(for: draft.suggestedCategory)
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

            case .movieTicket:
                if draft.movieCandidates.count > 1 {
                    detectedMovieCandidates = draft.movieCandidates
                    selectedMovieCandidateIndex = 0
                    applyMovieDraftFields(draft.movieCandidates[0])
                } else {
                    detectedMovieCandidates = []
                    selectedMovieCandidateIndex = 0
                    applyMovieDraftFields(draft)
                }
            }
        }

        if draft.detectedFields.isEmpty {
            ocrIsError = true
            ocrStatusMessage = "已读取文字，但未匹配到关键字段，可点「查看原文」手动核对。"
        } else {
            ocrIsError = false
            if draft.movieCandidates.count > 1 {
                ocrStatusMessage = "已识别 \(draft.movieCandidates.count) 张电影票（当前：\(draft.movieTitle ?? "第1张")）"
            } else {
                ocrStatusMessage = "已自动填入：\(draft.detectedFields.joined(separator: "、"))"
            }
            HapticManager.success()
        }
    }

    private func applyMovieDraftFields(_ draft: ParsedCardDraft) {
        movieTitle = draft.movieTitle ?? ""
        movieOriginalTitle = draft.originalTitle ?? ""
        cinemaName = draft.cinemaName ?? ""
        hallName = draft.hallName ?? ""
        movieSeatLabel = draft.movieSeatLabel ?? ""
        if let show = draft.showtime {
            movieShowtime = show
        }
        movieFormatLabel = draft.formatLabel ?? "2D"
        if let p = draft.price {
            moviePriceText = NSDecimalNumber(decimal: p).stringValue
        } else {
            moviePriceText = ""
        }
        if let ch = draft.movieChannel {
            movieChannel = ch
        }
        movieTicketCode = draft.ticketCode ?? ""
        if let suggestedStatus = draft.suggestedStatus {
            status = suggestedStatus
        }
    }

    private func batchSaveDetectedMovies() {
        guard !detectedMovieCandidates.isEmpty, let onBatchSave else { return }
        let themeCycle: [CardTheme] = [.cinemaThermal, .cinemaBoxOfficePink, .cinemaAmber, .cinemaIMAX, .cinemaFestival]
        let startThemeIdx = themeCycle.firstIndex(of: theme) ?? 0

        let builtCards: [FolioCard] = detectedMovieCandidates.enumerated().map { idx, draft in
            let title = (draft.movieTitle?.trimmingCharacters(in: .whitespaces).isEmpty == false)
                ? draft.movieTitle!.trimmingCharacters(in: .whitespaces)
                : "未命名影片"
            let cinema = (draft.cinemaName?.trimmingCharacters(in: .whitespaces).isEmpty == false)
                ? draft.cinemaName!.trimmingCharacters(in: .whitespaces)
                : "影院名称"
            let hall = (draft.hallName?.trimmingCharacters(in: .whitespaces).isEmpty == false)
                ? draft.hallName!.trimmingCharacters(in: .whitespaces)
                : "1号厅"
            let seat = (draft.movieSeatLabel?.trimmingCharacters(in: .whitespaces).isEmpty == false)
                ? draft.movieSeatLabel!.trimmingCharacters(in: .whitespaces)
                : "--排 --座"
            let fmt = (draft.formatLabel?.trimmingCharacters(in: .whitespaces).isEmpty == false)
                ? draft.formatLabel!.trimmingCharacters(in: .whitespaces)
                : "2D"
            let showtime = draft.showtime ?? Date()
            let cardStatus = draft.suggestedStatus ?? status
            let assignedTheme = themeCycle[(startThemeIdx + idx) % themeCycle.count]

            let payload = MovieTicketPayload(
                movieTitle: title,
                originalTitle: draft.originalTitle ?? "",
                cinemaName: cinema,
                hallName: hall,
                seatLabel: seat,
                showtime: showtime,
                formatLabel: fmt,
                price: draft.price ?? 0,
                currencyCode: "CNY",
                channel: draft.movieChannel ?? movieChannel,
                ticketCode: draft.ticketCode ?? "",
                hasWatchedStamp: cardStatus == .used,
                isStubTorn: false,
                rating: 0
            )
            return FolioCard(
                id: UUID(),
                category: .movieTicket,
                title: title,
                subtitle: "\(cinema) · \(payload.primaryFormatBadge)",
                status: cardStatus,
                theme: assignedTheme,
                issuedDate: showtime,
                redeemedDate: cardStatus == .used ? showtime : nil,
                isFavorite: false,
                notes: "",
                payload: .movieTicket(payload)
            )
        }

        HapticManager.success()
        onBatchSave(builtCards)
        dismiss()
    }

    private func shortMonthDay(_ date: Date) -> String {
        let cal = Calendar.current
        let m = cal.component(.month, from: date)
        let d = cal.component(.day, from: date)
        return String(format: "%02d-%02d", m, d)
    }
}
