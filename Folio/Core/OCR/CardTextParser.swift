import Foundation

struct ParsedCardDraft {
    var suggestedCategory: CardCategory
    var detectedFields: [String]
    var rawText: String

    // Gift card candidates
    var redeemCode: String?
    var amount: Decimal?
    var currencyCode: String?
    var regionLabel: String?
    var purchaseChannel: String?

    // Train ticket candidates
    var trainNumber: String?
    var departureStation: String?
    var arrivalStation: String?
    var departureTime: Date?
    var arrivalTime: Date?
    var carriage: String?
    var seatNumber: String?
    var seatClass: String?
    var gate: String?
    var price: Decimal?
    var orderNumber: String?
    var passengerName: String?

    // Movie ticket candidates
    var movieTitle: String?
    var originalTitle: String?
    var cinemaName: String?
    var hallName: String?
    var movieSeatLabel: String?
    var showtime: Date?
    var formatLabel: String?
    var movieChannel: String?
    var ticketCode: String?
}

enum CardTextParser {
    static func parse(_ rawText: String, preferredCategory: CardCategory? = nil) -> ParsedCardDraft {
        let normalized = rawText
            .replacingOccurrences(of: "：", with: ":")
            .replacingOccurrences(of: "，", with: ",")
            .replacingOccurrences(of: "￥", with: "¥")
            .replacingOccurrences(of: "　", with: " ")

        let isLikelyTicket = normalized.contains("车次")
            || normalized.contains("检票")
            || normalized.contains("限乘")
            || normalized.contains("当日当次")
            || normalized.contains("二等座")
            || normalized.contains("一等座")
            || normalized.contains("商务座")
            || normalized.contains("软卧")
            || normalized.contains("硬卧")
            || normalized.contains("硬座")
            || normalized.contains("无座")
            || normalized.contains("新空调")
            || firstMatch(in: normalized, pattern: #"([GDCZTKYLVSNP])\s*(\d{1,4})\s*次"#) != nil
            || firstMatch(in: normalized, pattern: #"\d{1,2}\s*车\s*\d{1,3}\s*号"#) != nil
            || normalized.contains("历时")
            || normalized.contains("经停站")
            || normalized.contains("发车时间")
            || firstMatch(in: normalized, pattern: #"([\u4e00-\u9fa5]{2,6})站?\s*(?:→|->|—|至|到|-)\s*([\u4e00-\u9fa5]{2,6})站?"#) != nil

        let isLikelyMovieTicket = normalized.contains("影城")
            || normalized.contains("影院")
            || normalized.contains("电影院")
            || normalized.contains("淘票票")
            || normalized.contains("猫眼")
            || normalized.contains("取票码")
            || normalized.contains("取票验证")
            || normalized.contains("影厅")
            || normalized.contains("电影票")
            || normalized.contains("影片")
            || normalized.localizedCaseInsensitiveContains("IMAX")
            || normalized.localizedCaseInsensitiveContains("CINITY")
            || normalized.contains("杜比影院")
            || normalized.contains("杜比全景声")
            || normalized.localizedCaseInsensitiveContains("CINEMA")
            || firstMatch(in: normalized, pattern: #"\d{1,2}\s*排\s*\d{1,2}\s*座"#) != nil
            || firstMatch(in: normalized, pattern: #"\d{1,2}\s*号?[^\n]{0,8}厅"#) != nil

        let isLikelyGiftCard = normalized.localizedCaseInsensitiveContains("Gift Card")
            || normalized.contains("礼品卡")
            || normalized.contains("兑换码")
            || normalized.localizedCaseInsensitiveContains("App Store")
            || firstMatch(in: normalized, pattern: #"[A-Z0-9]{4}[-\s][A-Z0-9]{4}[-\s][A-Z0-9]{4}[-\s][A-Z0-9]{4}"#) != nil
            || firstMatch(in: normalized, pattern: #"\bX[A-Z0-9]{15}\b"#) != nil

        let category: CardCategory
        if isLikelyMovieTicket && !isLikelyTicket && !isLikelyGiftCard {
            category = .movieTicket
        } else if isLikelyTicket && !isLikelyGiftCard && !isLikelyMovieTicket {
            category = .trainTicket
        } else if isLikelyGiftCard && !isLikelyTicket && !isLikelyMovieTicket {
            category = .giftCard
        } else if isLikelyMovieTicket {
            category = .movieTicket
        } else if isLikelyTicket {
            category = .trainTicket
        } else {
            category = preferredCategory ?? .giftCard
        }

        switch category {
        case .giftCard:
            return parseGiftCard(normalized, rawText: rawText)
        case .trainTicket:
            return parseTrainTicket(normalized, rawText: rawText)
        case .movieTicket:
            return parseMovieTicket(normalized, rawText: rawText)
        }
    }

    private static func parseGiftCard(_ text: String, rawText: String) -> ParsedCardDraft {
        var draft = ParsedCardDraft(suggestedCategory: .giftCard, detectedFields: [], rawText: rawText)

        // 1. Redeem code: grouped 4x4 or contiguous 16-char Apple-style code
        if let grouped = firstMatch(in: text, pattern: #"([A-Z0-9]{4}[-\s][A-Z0-9]{4}[-\s][A-Z0-9]{4}[-\s][A-Z0-9]{4})"#) {
            let clean = grouped.replacingOccurrences(of: " ", with: "-").uppercased()
            draft.redeemCode = clean
            draft.detectedFields.append("兑换码")
        } else if let appleCode = firstMatch(in: text, pattern: #"\b(X[A-Z0-9]{15})\b"#) {
            draft.redeemCode = formatInFours(appleCode.uppercased())
            draft.detectedFields.append("兑换码")
        } else if let compactCode = firstMatch(in: text, pattern: #"(?:兑换码|卡号|Code)[: ]*([A-Z0-9]{12,20})"# , group: 1) {
            draft.redeemCode = formatInFours(compactCode.uppercased())
            draft.detectedFields.append("兑换码")
        }

        // 2. Currency & Amount (15 major App Store currencies)
        let currencyRules: [(pattern: String, code: String, region: String, label: String)] = [
            (#"(?:HK\$|HKD)\s*(\d+(?:\.\d{1,2})?)"#, "HKD", "中国香港", "面值/港币"),
            (#"(?:NT\$|TWD)\s*(\d+(?:\.\d{1,2})?)"#, "TWD", "中国台湾", "面值/新台币"),
            (#"(?:CA\$|CAD)\s*(\d+(?:\.\d{1,2})?)"#, "CAD", "Canada", "面值/加元"),
            (#"(?:A\$|AU\$|AUD)\s*(\d+(?:\.\d{1,2})?)"#, "AUD", "Australia", "面值/澳元"),
            (#"(?:S\$|SGD)\s*(\d+(?:\.\d{1,2})?)"#, "SGD", "Singapore", "面值/新加坡元"),
            (#"(?:£|GBP)\s*(\d+(?:\.\d{1,2})?)"#, "GBP", "United Kingdom", "面值/英镑"),
            (#"(?:€|EUR)\s*(\d+(?:\.\d{1,2})?)"#, "EUR", "Europe", "面值/欧元"),
            (#"(?:₺|TRY|TL)\s*(\d+(?:\.\d{1,2})?)"#, "TRY", "Türkiye", "面值/土耳其里拉"),
            (#"(?:₩|KRW)\s*(\d+(?:,\d{3})*)"#, "KRW", "South Korea", "面值/韩元"),
            (#"(?:₹|INR)\s*(\d+(?:\.\d{1,2})?)"#, "INR", "India", "面值/印度卢比"),
            (#"(?:RM|MYR)\s*(\d+(?:\.\d{1,2})?)"#, "MYR", "Malaysia", "面值/林吉特"),
            (#"(?:฿|THB)\s*(\d+(?:\.\d{1,2})?)"#, "THB", "Thailand", "面值/泰铢"),
            (#"(?:USD|\$)\s*(\d+(?:\.\d{1,2})?)"#, "USD", "United States", "面值/美元"),
            (#"(?:JPY|円)\s*(\d+(?:,\d{3})*)"#, "JPY", "Japan", "面值/日元")
        ]

        var matchedCurrency = false
        for rule in currencyRules {
            if let rawVal = firstMatch(in: text, pattern: rule.pattern, group: 1) {
                let cleanVal = rawVal.replacingOccurrences(of: ",", with: "")
                if let dec = Decimal(string: cleanVal) {
                    draft.currencyCode = rule.code
                    draft.regionLabel = rule.region
                    draft.amount = dec
                    draft.detectedFields.append(rule.label)
                    matchedCurrency = true
                    break
                }
            }
        }

        if !matchedCurrency {
            if let cny = firstMatch(in: text, pattern: #"(?:¥|RMB|CNY)\s*(\d+(?:\.\d{1,2})?)"#, group: 1), let dec = Decimal(string: cny) {
                draft.currencyCode = text.contains("日本") || text.contains("円") ? "JPY" : "CNY"
                draft.regionLabel = draft.currencyCode == "JPY" ? "Japan" : "中国大陆"
                draft.amount = dec
                draft.detectedFields.append("面值")
            } else if let yuan = firstMatch(in: text, pattern: #"(\d+(?:\.\d{1,2})?)\s*元"#, group: 1), let dec = Decimal(string: yuan) {
                draft.currencyCode = "CNY"
                draft.regionLabel = "中国大陆"
                draft.amount = dec
                draft.detectedFields.append("面值")
            }
        }

        // 3. Purchase channel hints
        let knownChannels = ["天猫", "京东", "Apple Store", "Apple Online Store", "支付宝", "微信", "App Store"]
        if let channel = knownChannels.first(where: { text.localizedCaseInsensitiveContains($0) }) {
            draft.purchaseChannel = channel
            draft.detectedFields.append("购买渠道")
        }

        return draft
    }

    private static func parseTrainTicket(_ text: String, rawText: String) -> ParsedCardDraft {
        var draft = ParsedCardDraft(suggestedCategory: .trainTicket, detectedFields: [], rawText: rawText)
        let allLines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }

        // Strip bottom 12306 promotional banners ("美好旅途" / "订酒店" / "更多服务" / "优惠券")
        // so ad numbers like "200元优惠券" or "30元白条券" never pollute ticket price/fields.
        let adCutoff = allLines.firstIndex(where: {
            $0.contains("美好旅途") || $0.contains("订酒店") || $0.contains("更多服务") || $0.contains("优惠券")
        }) ?? allLines.count
        let lines = Array(allLines.prefix(adCutoff))
        let ticketText = lines.joined(separator: "\n")

        // 1. Train number (handles G12, D701, T262次, K123, V4336, S201, etc.)
        if let regex = try? NSRegularExpression(pattern: #"(?<![A-Z0-9])([GDCZTKYLVSNP])\s*(\d{1,4})\s*次?"#, options: [.caseInsensitive]) {
            let range = NSRange(text.startIndex..., in: text)
            let matches = regex.matches(in: text, range: range)
            if let best = matches.first(where: { m in
                guard let full = Range(m.range, in: text) else { return false }
                return text[full].contains("次")
            }) ?? matches.first(where: { m in
                guard let r2 = Range(m.range(at: 2), in: text) else { return false }
                return text[r2].count <= 4
            }),
               let r1 = Range(best.range(at: 1), in: text),
               let r2 = Range(best.range(at: 2), in: text) {
                draft.trainNumber = (String(text[r1]) + String(text[r2])).uppercased()
                draft.detectedFields.append("车次")
            }
        }

        // 2. Route
        // Mode A: arrow / 至 separator ("上海虹桥 → 北京南")
        if let regex = try? NSRegularExpression(pattern: #"([\u4e00-\u9fa5]{2,6})站?\s*(?:→|->|—|–|至|到|-)\s*([\u4e00-\u9fa5]{2,6})站?"#),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let r1 = Range(match.range(at: 1), in: text),
           let r2 = Range(match.range(at: 2), in: text) {
            draft.departureStation = cleanStationName(String(text[r1]))
            draft.arrivalStation = cleanStationName(String(text[r2]))
            draft.detectedFields.append("站点")
        }
        // Mode B: 12306 order detail line ("阳谷〉 历时27分 经停站 08:10 聊城〉")
        else if let route12306 = lines.first(where: { $0.contains("历时") || $0.contains("经停站") }),
                let regex = try? NSRegularExpression(pattern: #"([\u4e00-\u9fa5]{2,6})\s*[〉>》]?\s*.*?(?:历时|经停站).*?([\u4e00-\u9fa5]{2,6})\s*[〉>》]?\s*$"#),
                let match = regex.firstMatch(in: route12306, range: NSRange(route12306.startIndex..., in: route12306)),
                let r1 = Range(match.range(at: 1), in: route12306),
                let r2 = Range(match.range(at: 2), in: route12306) {
            draft.departureStation = cleanStationName(String(route12306[r1]))
            draft.arrivalStation = cleanStationName(String(route12306[r2]))
            draft.detectedFields.append("站点")
        }
        // Mode C: classic paper ticket row ("哈尔滨 T262次 大 连")
        else if let train = draft.trainNumber,
                let routeRow = lines.first(where: { line in
                    let squashed = line.replacingOccurrences(of: " ", with: "").uppercased()
                    return squashed.contains(train)
                }) {
            let pattern = #"(.*?)(?:[GDCZTKYLVSNP]\s*\d{1,4}\s*次?)(.*)"#
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
               let match = regex.firstMatch(in: routeRow, range: NSRange(routeRow.startIndex..., in: routeRow)),
               let leftRange = Range(match.range(at: 1), in: routeRow),
               let rightRange = Range(match.range(at: 2), in: routeRow) {
                let left = extractChineseStation(from: String(routeRow[leftRange]))
                let right = extractChineseStation(from: String(routeRow[rightRange]))
                if let left, let right {
                    draft.departureStation = left
                    draft.arrivalStation = right
                    draft.detectedFields.append("站点")
                }
            }
        }

        // Mode D: Time + adjacent station pairs across the entire order (handles ImageAnalyzer left-column-then-right-column order:
        // "08:46\n聊城>" ... "12:30\n北京丰台〉")
        if draft.departureStation == nil || draft.arrivalStation == nil {
            let pairs = extractTimeStationPairs(from: lines)
            if pairs.count >= 2 {
                draft.departureStation = pairs[0].station
                draft.arrivalStation = pairs[1].station
                draft.detectedFields.append("站点")
            }
        }

        // Mode E: fallback for 12306 screenshots where stations land inside header block without time pairs
        if draft.departureStation == nil || draft.arrivalStation == nil {
            let headerLines = extractTicketHeaderLines(from: lines)
            let uiChromeWords: Set<String> = [
                "订单详情", "订单号", "复制", "下单时间", "经停站", "发车时间",
                "车票当日当次有效", "限乘当日当次车", "变更到站", "改签", "退票",
                "订酒店", "去预定", "去查看", "退改说明", "立即分享", "成人票", "学生票", "儿童票",
                "星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日", "星期天"
            ]

            var foundStations: [String] = []
            if let regex = try? NSRegularExpression(pattern: #"[\u4e00-\u9fa5]{2,6}"#) {
                for line in headerLines {
                    let cleanedLine = line
                        .replacingOccurrences(of: #"历时\d+小时\d*分?"#, with: "", options: .regularExpression)
                        .replacingOccurrences(of: #"历时\d+时?\d*分?"#, with: "", options: .regularExpression)
                        .replacingOccurrences(of: #"下单时间.*"#, with: "", options: .regularExpression)
                        .replacingOccurrences(of: #"订单号.*"#, with: "", options: .regularExpression)
                    let range = NSRange(cleanedLine.startIndex..., in: cleanedLine)
                    for match in regex.matches(in: cleanedLine, range: range) {
                        if let r = Range(match.range, in: cleanedLine) {
                            let s = cleanStationName(String(cleanedLine[r]))
                            let isChrome = uiChromeWords.contains(s)
                                || s.contains("订单")
                                || s.contains("时间")
                                || s.contains("经停")
                                || s.contains("历时")
                                || s.contains("复制")
                                || s.contains("星期")
                                || s.contains("车票")
                                || s.contains("酒店")
                            if s.count >= 2 && !isChrome && !foundStations.contains(s) {
                                foundStations.append(s)
                            }
                        }
                    }
                }
            }
            if foundStations.count >= 2 {
                draft.departureStation = foundStations[0]
                draft.arrivalStation = foundStations[1]
                draft.detectedFields.append("站点")
            }
        }

        // 3. Departure & Arrival Date/Time
        if let dt = parseDepartureDate(from: text) {
            draft.departureTime = dt
            draft.detectedFields.append("出发时间")
            if let arrTime = parseArrivalTime(from: text, lines: lines, baseDate: dt) {
                draft.arrivalTime = arrTime
            }
        } else if let splitDate = parseSplitOrderDates(from: text, lines: lines, trainNumber: draft.trainNumber) {
            draft.departureTime = splitDate.departure
            draft.arrivalTime = splitDate.arrival
            draft.detectedFields.append("出发时间")
        }

        // 4. Carriage & seat (handles high-speed "05车08F号" AND sleeper/classic "10车030 号上铺")
        if let carriage = firstMatch(in: text, pattern: #"(\d{1,2})\s*车"#, group: 1) {
            draft.carriage = String(format: "%02d车", Int(carriage) ?? 0)
            draft.detectedFields.append("车厢")
        }
        if let seatHighSpeed = firstMatch(in: text, pattern: #"(\d{1,2})\s*([A-DF])\s*号?"#, group: 0) {
            let cleaned = seatHighSpeed
                .replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: "号", with: "")
                .uppercased()
            draft.seatNumber = "\(cleaned)号"
            draft.detectedFields.append("座位")
        } else if let seatClassic = firstMatch(in: text, pattern: #"车\s*(\d{1,3})\s*号\s*([上中下]铺)?"#, group: 1) {
            let berth = firstMatch(in: text, pattern: #"车\s*\d{1,3}\s*号\s*([上中下]铺)"#, group: 1) ?? ""
            draft.seatNumber = "\(seatClassic)号\(berth)"
            draft.detectedFields.append("座位")
        }

        // 5. Seat class (prefer longer specific name like 新空调软卧)
        let classes = [
            "新空调软卧", "新空调硬卧", "新空调硬座", "新空调软座",
            "商务座", "特等座", "一等座", "二等座", "动卧", "高级软卧", "软卧", "硬卧", "软座", "硬座", "无座"
        ]
        if let seatClass = classes.first(where: { text.replacingOccurrences(of: " ", with: "").contains($0) }) {
            draft.seatClass = seatClass
            draft.detectedFields.append("席别")
        }

        // 6. Gate (检票口 12A / 检票: 8B)
        if let gate = firstMatch(in: text, pattern: #"检票口?\s*[: ]?\s*([A-Z]?\d{1,2}[A-Z]?)"#, group: 1) {
            draft.gate = gate.uppercased()
            draft.detectedFields.append("检票口")
        }

        // 7. Price (scoped to ticketText without bottom ads; handles ¥336.00元, ¥11, ·71, 336.00元)
        if let price = firstMatch(in: ticketText, pattern: #"(?:¥|Y|票价[: ]?)\s*(\d+(?:\.\d{1,2})?)"#, group: 1),
           let dec = Decimal(string: price) {
            draft.price = dec
            draft.detectedFields.append("票价")
        } else if let dotPrice = firstMatch(in: ticketText, pattern: #"(?m)^[·•\.,\-]\s*(\d+(?:\.\d{1,2})?)\s*$"#, group: 1),
                  let dec = Decimal(string: dotPrice) {
            draft.price = dec
            draft.detectedFields.append("票价")
        } else if let priceYuan = firstMatch(in: ticketText, pattern: #"(\d+(?:\.\d{1,2})?)\s*元"#, group: 1),
                  let dec = Decimal(string: priceYuan) {
            draft.price = dec
            draft.detectedFields.append("票价")
        }

        // 8. Order / ticket serial number (removes strict trailing \b so "E618798262复制" still matches)
        if let longCode = firstMatch(in: text, pattern: #"(\d{10,16}[A-Z]\d{5,8})"#, group: 1) {
            draft.orderNumber = longCode.uppercased()
            draft.detectedFields.append("票号")
        } else if let eOrder = firstMatch(in: text, pattern: #"(?<![A-Z0-9])(E\d{8,12})"#, group: 1) {
            draft.orderNumber = eOrder.uppercased()
            draft.detectedFields.append("订单号")
        } else if let shortSerial = firstMatch(in: text, pattern: #"(?<![A-Z0-9])([A-Z]\d{6})(?!\d)"#, group: 1) {
            draft.orderNumber = shortSerial.uppercased()
            draft.detectedFields.append("票号")
        }

        // 9. Passenger name (handles explicit labels, masked-ID + name on blue tickets, or name next to 成人票/学生票)
        if let extractedName = extractPassengerName(from: text) {
            draft.passengerName = extractedName
            draft.detectedFields.append("乘车人")
        }

        return draft
    }

    private static func parseMovieTicket(_ text: String, rawText: String) -> ParsedCardDraft {
        var draft = ParsedCardDraft(suggestedCategory: .movieTicket, detectedFields: [], rawText: rawText)
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // Strip trailing promotional / concession banners
        let adCutoff = lines.firstIndex(where: {
            $0.contains("爆米花") || $0.contains("观影小食") || $0.contains("退改签须知") || $0.contains("更多影院服务")
        }) ?? lines.count
        let scopeLines = Array(lines.prefix(adCutoff))
        let scopedText = scopeLines.joined(separator: "\n")

        // 1. Cinema Name
        if let cinemaLine = scopeLines.first(where: { line in
            (line.contains("影城") || line.contains("影院") || line.contains("电影院") || line.localizedCaseInsensitiveContains("CINEMA"))
                && !line.contains("影院直出")
                && !line.contains("自助取票")
        }) {
            var cleanedCinema = cinemaLine
            if let matched = firstMatch(
                in: cinemaLine,
                pattern: #"([\u4e00-\u9fa5A-Za-z0-9·\s]{2,22}(?:影城|影院|电影院|CINEMA)(?:\s*[\(（·\-][^\n\)）]{1,16}[\)）]?)?)"#,
                group: 1
            ) {
                cleanedCinema = matched
            }
            cleanedCinema = cleanedCinema
                .replacingOccurrences(of: #"^(?:【[^】]+】|影院[: ]*)"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleanedCinema.isEmpty {
                draft.cinemaName = cleanedCinema
                draft.detectedFields.append("影院")
            }
        }

        // 2. Movie Title (prefer 《...》, then explicit 影片: label, then prominent title line)
        if let quotedTitle = firstMatch(in: scopedText, pattern: #"《([^》\n]{1,36})》"#, group: 1) {
            draft.movieTitle = cleanMovieTitle(quotedTitle)
            draft.detectedFields.append("片名")
        } else if let labeledTitle = firstMatch(in: scopedText, pattern: #"(?:影片|片名|电影)[: ]*([^\n]{1,36})"#, group: 1) {
            draft.movieTitle = cleanMovieTitle(labeledTitle)
            draft.detectedFields.append("片名")
        } else {
            let skipKeywords = [
                "订单", "淘票票", "猫眼", "万达电影", "影城", "影院", "电影院", "取票",
                "票价", "实付", "服务费", "座位", "影厅", "开场", "时间", "扫码", "序列号",
                "网售", "影票联", "副券", "NO.", "退票", "改签"
            ]
            if let candidate = scopeLines.first(where: { line in
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.count >= 2, trimmed.count <= 34 else { return false }
                if skipKeywords.contains(where: { trimmed.localizedCaseInsensitiveContains($0) }) { return false }
                if firstMatch(in: trimmed, pattern: #"^\d{2,4}[-/\.:年]"#) != nil { return false }
                if firstMatch(in: trimmed, pattern: #"\d{1,2}\s*排\s*\d{1,2}\s*座"#) != nil { return false }
                return trimmed.range(of: #"[\u4e00-\u9fa5A-Za-z]"#, options: .regularExpression) != nil
            }) {
                draft.movieTitle = cleanMovieTitle(candidate)
                draft.detectedFields.append("片名")
            }
        }

        // 3. Format & Language Label
        var formatParts: [String] = []
        let techTags: [(pattern: String, label: String)] = [
            (#"IMAX\s*3D"#, "IMAX 3D"),
            (#"IMAX\s*2D"#, "IMAX 2D"),
            (#"IMAX"#, "IMAX"),
            (#"CINITY\s*3D"#, "CINITY 3D"),
            (#"CINITY"#, "CINITY 2D"),
            (#"杜比视界|Dolby\s*Vision"#, "杜比视界"),
            (#"杜比全景声|Dolby\s*Atmos"#, "杜比全景声"),
            (#"杜比影院|Dolby\s*Cinema"#, "杜比影院"),
            (#"中国巨幕|CGS"#, "CGS中国巨幕"),
            (#"4DX"#, "4DX"),
            (#"ScreenX"#, "ScreenX"),
            (#"4K\s*修复|修复版"#, "2D 修复版"),
            (#"3D"#, "3D"),
            (#"2D"#, "2D")
        ]
        for item in techTags {
            if firstMatch(in: scopedText, pattern: item.pattern) != nil {
                formatParts.append(item.label)
                break
            }
        }
        let langTags = ["英语原版", "日语原版", "粤语原版", "原版", "英语", "日语", "粤语", "韩语", "国语"]
        if let lang = langTags.first(where: { scopedText.contains($0) }) {
            formatParts.append(lang)
        }
        if !formatParts.isEmpty {
            draft.formatLabel = formatParts.joined(separator: " · ")
            draft.detectedFields.append("制式")
        }

        // 4. Hall Name (e.g. "3号激光IMAX厅", "6号杜比全景声厅", "1号学术报告厅", "5厅")
        if let hall = firstMatch(
            in: scopedText,
            pattern: #"((?:\d{1,2}\s*号?|[A-Z]\s*号?)[^\s,，。：:\n]{0,12}(?:激光|IMAX|CINITY|杜比|全景声|巨幕|VIP|学术报告|特效)?厅)"#,
            group: 1
        ) {
            draft.hallName = hall.replacingOccurrences(of: " ", with: "")
            draft.detectedFields.append("影厅")
        } else if let hallByLabel = firstMatch(in: scopedText, pattern: #"影厅[: ]*([^\s\n]{2,16})"#, group: 1) {
            draft.hallName = hallByLabel
            draft.detectedFields.append("影厅")
        }

        // 5. Seat Label (supports Chinese "7排12座" / multi-seat and English "Row E Seat 12" / "F12")
        if let seatRegex = try? NSRegularExpression(pattern: #"(\d{1,2})\s*排\s*(\d{1,2})\s*座"#) {
            let matches = seatRegex.matches(in: scopedText, range: NSRange(scopedText.startIndex..., in: scopedText))
            var formattedSeats: [String] = []
            for m in matches.prefix(2) {
                if let r1 = Range(m.range(at: 1), in: scopedText),
                   let r2 = Range(m.range(at: 2), in: scopedText),
                   let row = Int(scopedText[r1]),
                   let col = Int(scopedText[r2]) {
                    let item = String(format: "%02d排 %02d座", row, col)
                    if !formattedSeats.contains(item) {
                        formattedSeats.append(item)
                    }
                }
            }
            if !formattedSeats.isEmpty {
                draft.movieSeatLabel = formattedSeats.joined(separator: " / ")
                draft.detectedFields.append("座位")
            }
        }
        if draft.movieSeatLabel == nil {
            if let enSeat = firstMatch(in: scopedText, pattern: #"(?:ROW\s*([A-Z])\s*SEAT\s*(\d{1,2})|SEAT[: ]*([A-Z]\d{1,2}))"#) {
                draft.movieSeatLabel = enSeat.uppercased()
                draft.detectedFields.append("座位")
            }
        }

        // 6. Showtime
        if let dt = parseDepartureDate(from: scopedText) {
            draft.showtime = dt
            draft.detectedFields.append("放映时间")
        } else if let splitDt = parseMovieSplitDateTime(from: scopedText) {
            draft.showtime = splitDt
            draft.detectedFields.append("放映时间")
        }

        // 7. Price (avoid service fee or coupon amounts)
        if let priceStr = firstMatch(in: scopedText, pattern: #"(?:实付|票价|总价|合计)[: ]*¥?\s*(\d+(?:\.\d{1,2})?)"#, group: 1)
            ?? firstMatch(in: scopedText, pattern: #"¥\s*(\d+(?:\.\d{1,2})?)"#, group: 1)
            ?? firstMatch(in: scopedText, pattern: #"(\d+(?:\.\d{1,2})?)\s*元"#, group: 1),
           let dec = Decimal(string: priceStr) {
            draft.price = dec
            draft.detectedFields.append("票价")
        }

        // 8. Purchase Channel
        let knownMovieChannels = ["淘票票", "猫眼电影", "猫眼", "万达电影", "抖音", "微信电影", "CGV", "UME", "英皇"]
        if let channel = knownMovieChannels.first(where: { scopedText.localizedCaseInsensitiveContains($0) }) {
            draft.movieChannel = channel
            draft.detectedFields.append("渠道")
        }

        // 9. Ticket Code / Barcode
        if let code = firstMatch(in: text, pattern: #"(?:取票条码|取票码|取票验证码|验证码|序列号|票号|电影票号)[: ]*([A-Z0-9][A-Z0-9\s\-]{5,24})"#, group: 1) {
            let cleaned = code
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: #"[^A-Z0-9 ]"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if cleaned.count >= 6 {
                draft.ticketCode = cleaned
                draft.detectedFields.append("取票码")
            }
        }

        return draft
    }

    private static func cleanMovieTitle(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned = cleaned.replacingOccurrences(
            of: #"\s*[\(\[（【](?:[^\)）\]】]*(?:IMAX|CINITY|2D|3D|杜比|原版|国语|英语|日语|粤语|修复)[^\)）\]】]*)[\)\]）】]"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseMovieSplitDateTime(from text: String) -> Date? {
        let calendar = Calendar.current
        let now = Date()
        let currentYear = calendar.component(.year, from: now)

        var year = currentYear
        var month = calendar.component(.month, from: now)
        var day = calendar.component(.day, from: now)
        var hasDate = false

        if let ymd = firstMatch(in: text, pattern: #"(20\d{2})[年\-/\.](\d{1,2})[月\-/\.](\d{1,2})"#) {
            let nums = ymd.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }
            if nums.count == 3 {
                year = nums[0]; month = nums[1]; day = nums[2]
                hasDate = true
            }
        } else if let md = firstMatch(in: text, pattern: #"(\d{1,2})\s*月\s*(\d{1,2})\s*日?"#) {
            let nums = md.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }
            if nums.count == 2 {
                month = nums[0]; day = nums[1]
                hasDate = true
            }
        } else if text.contains("今天") || text.contains("今日") {
            hasDate = true
        } else if text.contains("明天") || text.contains("明日") {
            if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) {
                year = calendar.component(.year, from: tomorrow)
                month = calendar.component(.month, from: tomorrow)
                day = calendar.component(.day, from: tomorrow)
                hasDate = true
            }
        }

        guard let hm = firstMatch(in: text, pattern: #"(?<!\d)(\d{1,2}:\d{2})(?!\d)"#, group: 1) else {
            return nil
        }
        let parts = hm.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, parts[0] < 24, parts[1] < 60, hasDate else {
            return nil
        }

        var dc = DateComponents()
        dc.year = year
        dc.month = month
        dc.day = day
        dc.hour = parts[0]
        dc.minute = parts[1]
        return calendar.date(from: dc)
    }

    private static func extractPassengerName(from text: String) -> String? {
        let patterns = [
            // Explicit labels: 乘车人: 张三 / 旅客 张三 / 姓名: 张三
            #"(?:乘车人|旅客|姓名)\s*[:：]?\s*([\u4e00-\u9fa5]{2,4})"#,
            // Masked ID followed by name: 2323021957****1329 张三 / 1101**********1234 张三
            #"\d{4,10}\*{2,10}\d{2,4}\s*([\u4e00-\u9fa5]{2,4})"#,
            // Name followed by ticket type or seat class: 张三 成人票 / 张三(学生)
            #"([\u4e00-\u9fa5]{2,4})\s*[\(（]?(?:成人票|学生票|儿童票|成人|学生)[\)）]?"#
        ]

        let stopWords: Set<String> = [
            "限乘", "当日", "当次", "车次", "检票", "二等", "一等", "商务", "软卧", "硬卧",
            "硬座", "软座", "无座", "成人", "学生", "儿童", "仅作", "个人", "纪念", "收藏",
            "凭证", "报销", "车票", "车站", "新空", "空调", "动车", "高铁", "开车", "到达",
            "出发", "订单", "票价", "检票口", "乘车人", "旅客", "姓名"
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
                continue
            }
            let range = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: range) {
                guard match.numberOfRanges > 1,
                      let r = Range(match.range(at: 1), in: text) else {
                    continue
                }
                let candidate = String(text[r]).trimmingCharacters(in: .whitespacesAndNewlines)
                if candidate.count >= 2 && candidate.count <= 4 && !stopWords.contains(candidate) {
                    return candidate
                }
            }
        }

        // Also handle label on previous line, name on the next line
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        for idx in 0..<(lines.count - 1) {
            if lines[idx].contains("乘车人") || lines[idx].contains("旅客") || lines[idx].contains("姓名") {
                let next = lines[idx + 1]
                if let candidate = firstMatch(in: next, pattern: #"^([\u4e00-\u9fa5]{2,4})$"#, group: 1),
                   !stopWords.contains(candidate) {
                    return candidate
                }
            }
        }

        return nil
    }

    private static func cleanStationName(_ raw: String) -> String {
        raw.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "站", with: "")
            .replacingOccurrences(of: "售", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func extractChineseStation(from segment: String) -> String? {
        let onlyChinese = segment.unicodeScalars
            .filter { $0.value >= 0x4E00 && $0.value <= 0x9FFF }
            .map { String($0) }
            .joined()
        let cleaned = cleanStationName(onlyChinese)
        guard cleaned.count >= 2 && cleaned.count <= 6 else { return nil }
        return cleaned
    }

    private static func parseDepartureDate(from text: String) -> Date? {
        let calendar = Calendar.current
        let currentYear = calendar.component(.year, from: Date())
        let compact = text.replacingOccurrences(of: " ", with: "")

        let fullPattern = #"(20\d{2})[年\-/\.](\d{1,2})[月\-/\.](\d{1,2})日?(\d{1,2}):(\d{2})"#
        if let regex = try? NSRegularExpression(pattern: fullPattern),
           let match = regex.firstMatch(in: compact, range: NSRange(compact.startIndex..., in: compact)) {
            let comps = (1...5).compactMap { idx -> Int? in
                guard let r = Range(match.range(at: idx), in: compact) else { return nil }
                return Int(compact[r])
            }
            if comps.count == 5 {
                var dc = DateComponents()
                dc.year = comps[0]
                dc.month = comps[1]
                dc.day = comps[2]
                dc.hour = comps[3]
                dc.minute = comps[4]
                return calendar.date(from: dc)
            }
        }

        let shortPattern = #"(\d{1,2})月(\d{1,2})日(\d{1,2}):(\d{2})"#
        if let regex = try? NSRegularExpression(pattern: shortPattern),
           let match = regex.firstMatch(in: compact, range: NSRange(compact.startIndex..., in: compact)) {
            let comps = (1...4).compactMap { idx -> Int? in
                guard let r = Range(match.range(at: idx), in: compact) else { return nil }
                return Int(compact[r])
            }
            if comps.count == 4 {
                var dc = DateComponents()
                dc.year = currentYear
                dc.month = comps[0]
                dc.day = comps[1]
                dc.hour = comps[2]
                dc.minute = comps[3]
                return calendar.date(from: dc)
            }
        }

        return nil
    }

    private static func parseArrivalTime(from text: String, lines: [String], baseDate: Date) -> Date? {
        // Look for duration like "历时3小时44分", "历时2时15分", or "历时27分"
        if let regex = try? NSRegularExpression(pattern: #"历时\s*(\d{1,2})\s*小?时\s*(\d{1,2})\s*分"#),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let r1 = Range(match.range(at: 1), in: text),
           let r2 = Range(match.range(at: 2), in: text),
           let hours = Int(text[r1]),
           let mins = Int(text[r2]) {
            return baseDate.addingTimeInterval(TimeInterval((hours * 60 + mins) * 60))
        }
        if let minStr = firstMatch(in: text, pattern: #"历时\s*(\d{1,3})\s*分"#, group: 1), let mins = Int(minStr) {
            return baseDate.addingTimeInterval(TimeInterval(mins * 60))
        }
        return nil
    }

    /// Finds `(HH:MM, Station)` pairs anywhere in the ticket body (excluding bottom ads).
    /// Handles both same-line ("08:10 聊城〉") and stacked-line ("08:46\n聊城>" / "12:30\n北京丰台〉").
    private static func extractTimeStationPairs(from lines: [String]) -> [(time: String, station: String)] {
        let stopLineIdx = lines.firstIndex(where: {
            $0.contains("美好旅途") || $0.contains("订酒店") || $0.contains("更多服务")
        }) ?? lines.count
        let scope = Array(lines.prefix(stopLineIdx))

        let badWords: Set<String> = [
            "订单详情", "订单号", "复制", "下单时间", "经停站", "发车时间", "变更到站",
            "改签", "退票", "成人票", "学生票", "儿童票", "长者优惠", "退改说明", "过道",
            "车票当日当次有效", "限乘当日当次车", "已出站"
        ]

        var pairs: [(String, String)] = []
        for idx in 0..<scope.count {
            let line = scope[idx]
            guard let hm = firstMatch(in: line, pattern: #"(?<!\d)(\d{1,2}:\d{2})(?!\d)"#, group: 1) else {
                continue
            }
            // Skip status bar time at line 0 if followed by 订单详情
            if idx == 0 && scope.count > 1 && scope[1].contains("订单详情") {
                continue
            }

            // Case 1: Station on the SAME line right after HH:MM ("08:10 聊城〉")
            if let sameLineStation = firstMatch(in: line, pattern: #"\d{1,2}:\d{2}\s*([\u4e00-\u9fa5]{2,6})\s*[〉>》]?"#, group: 1) {
                let s = cleanStationName(sameLineStation)
                if s.count >= 2 && !badWords.contains(s) {
                    pairs.append((hm, s))
                    continue
                }
            }

            // Case 2: Station on the NEXT line ("08:46" followed by "聊城>" or "北京丰台〉")
            if idx + 1 < scope.count {
                let nextLine = scope[idx + 1]
                if let nextStation = firstMatch(in: nextLine, pattern: #"^([\u4e00-\u9fa5]{2,6})\s*[〉>》]?$"#, group: 1) {
                    let s = cleanStationName(nextStation)
                    if s.count >= 2 && !badWords.contains(s) {
                        pairs.append((hm, s))
                        continue
                    }
                }
            }
        }
        return pairs
    }

    private static func extractTicketHeaderLines(from lines: [String]) -> [String] {
        // Slice lines between the top title/order row and "发车时间" / "变更到站" / passenger row
        let startIdx: Int
        if let idx = lines.firstIndex(where: { $0.contains("订单详情") || $0.contains("订单号") }) {
            startIdx = idx
        } else {
            startIdx = 0
        }

        let endIdx: Int
        if let idx = lines[startIdx...].firstIndex(where: {
            $0.contains("发车时间") || $0.contains("变更到站") || $0.contains("成人票") || $0.contains("学生票")
        }) {
            endIdx = idx
        } else {
            endIdx = min(lines.count, startIdx + 12)
        }

        guard startIdx < endIdx else { return Array(lines.prefix(10)) }
        return Array(lines[startIdx..<endIdx])
    }

    private static func parseSplitOrderDates(from text: String, lines: [String], trainNumber: String?) -> (departure: Date, arrival: Date?)? {
        let calendar = Calendar.current
        // Look specifically for "发车时间: 2026.12.17" first, otherwise any YYYY.MM.DD date (avoiding 下单时间)
        let dateString = firstMatch(in: text, pattern: #"发车时间\s*[: ]?\s*(20\d{2}[年\-/\.]\d{1,2}[月\-/\.]\d{1,2})"#, group: 1)
            ?? lines.first(where: { !$0.contains("下单时间") && !$0.contains("活动日期") })
                .flatMap { firstMatch(in: $0, pattern: #"(20\d{2}[年\-/\.]\d{1,2}[月\-/\.]\d{1,2})"#, group: 1) }

        guard let dateString else { return nil }
        let nums = dateString.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }
        guard nums.count == 3 else { return nil }

        // Extract departure & arrival times: prefer matched (HH:MM, Station) pairs first, then header block times
        let timeStationPairs = extractTimeStationPairs(from: lines)
        let headerLines = extractTicketHeaderLines(from: lines)
        let headerTimes: [String]
        if timeStationPairs.count >= 2 {
            headerTimes = [timeStationPairs[0].time, timeStationPairs[1].time]
        } else {
            headerTimes = headerLines.flatMap { line -> [String] in
                guard let regex = try? NSRegularExpression(pattern: #"(?<!\d)(\d{1,2}:\d{2})(?!\d)"#) else { return [] }
                let range = NSRange(line.startIndex..., in: line)
                return regex.matches(in: line, range: range).compactMap { m in
                    Range(m.range(at: 1), in: line).map { String(line[$0]) }
                }
            }
        }

        var depHour = 0, depMin = 0
        var hasDep = false
        if let firstHM = headerTimes.first {
            let parts = firstHM.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 && parts[0] < 24 && parts[1] < 60 {
                depHour = parts[0]
                depMin = parts[1]
                hasDep = true
            }
        }

        var dc = DateComponents()
        dc.year = nums[0]
        dc.month = nums[1]
        dc.day = nums[2]
        dc.hour = depHour
        dc.minute = depMin
        guard let depDate = calendar.date(from: dc) else { return nil }

        var arrDate: Date? = nil
        if headerTimes.count >= 2 {
            let parts = headerTimes[1].split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 && parts[0] < 24 && parts[1] < 60 {
                var arrDC = dc
                arrDC.hour = parts[0]
                arrDC.minute = parts[1]
                if let candidate = calendar.date(from: arrDC) {
                    arrDate = candidate < depDate ? candidate.addingTimeInterval(86400) : candidate
                }
            }
        } else if hasDep, let dur = parseArrivalTime(from: text, lines: lines, baseDate: depDate) {
            arrDate = dur
        }

        return (depDate, arrDate)
    }

    private static func firstMatch(in text: String, pattern: String, group: Int = 0) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              group < match.numberOfRanges,
              let swiftRange = Range(match.range(at: group), in: text)
        else {
            return nil
        }
        return String(text[swiftRange])
    }

    private static func formatInFours(_ input: String) -> String {
        var result: [String] = []
        var idx = input.startIndex
        while idx < input.endIndex {
            let end = input.index(idx, offsetBy: 4, limitedBy: input.endIndex) ?? input.endIndex
            result.append(String(input[idx..<end]))
            idx = end
        }
        return result.joined(separator: "-")
    }
}
