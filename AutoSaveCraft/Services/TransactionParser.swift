import Foundation

struct ParsedTransaction: Equatable {
    let type: TransactionType
    let amount: Decimal
    let merchant: String
    let category: String
    let status: ParseStatus
}

enum ParseError: Error, Equatable {
    case emptyInput
    case amountNotFound
}

struct TransactionParser {
    private static let amountPattern = #"([0-9]{1,3}(?:,[0-9]{3})+(?:\.[0-9]{1,2})?|[0-9]+(?:\.[0-9]{1,2})?)"#
    private static let noiseKeywords = [
        "交易单号", "订单号", "余额", "验证码", "优惠", "手续费", "尾号"
    ]

    private struct PatternRule {
        let type: TransactionType
        let regex: NSRegularExpression
    }

    private static let rules: [PatternRule] = {
        let specs: [(TransactionType, String)] = [
            // 退款优先，避免被支出/收入误匹配
            (.refund, #"(?:退款|退回|refunded|refund)[^0-9]{0,8}?(?:¥|\$)?\s*"# + amountPattern + #"元?"#),
            // 支出
            (.expense, #"微信(?:支付|付款)[^0-9]{0,8}?(?:付款|支付)?[^0-9]{0,8}?"# + amountPattern + #"元?"#),
            (.expense, #"支付宝[^0-9]{0,8}?(?:付款|消费)[^0-9]{0,8}?"# + amountPattern + #"元?"#),
            (.expense, #"【[^】]+】.*?(?:支出|消费|扣款)[^0-9]{0,8}?"# + amountPattern + #"元?"#),
            (.expense, #"(?:paid|charged|debited)[^0-9]{0,8}?(?:¥|\$)?\s*"# + amountPattern),
            // 收入
            (.income, #"微信(?:收款|红包|转账)[^0-9]{0,8}?(?:到账|收入)?[^0-9]{0,8}?"# + amountPattern + #"元?"#),
            (.income, #"支付宝[^0-9]{0,8}?(?:收入|收款|到账)[^0-9]{0,8}?"# + amountPattern + #"元?"#),
            (.income, #"【[^】]+】.*?(?:收入|入账|到账)[^0-9]{0,8}?"# + amountPattern + #"元?"#),
            (.income, #"(?:received|credited|income)[^0-9]{0,8}?(?:¥|\$)?\s*"# + amountPattern)
        ]

        return specs.compactMap { type, pattern in
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
                return nil
            }
            return PatternRule(type: type, regex: regex)
        }
    }()

    private static let standaloneAmountRegex: NSRegularExpression? = {
        try? NSRegularExpression(pattern: amountPattern, options: [.caseInsensitive])
    }()

    private static let merchantLabelRegex: NSRegularExpression? = {
        try? NSRegularExpression(
            pattern: #"(?:商户|收款方)\s*[:：]\s*([^,，。;；\n]+)|\bat\s+([^,，。;；\n]+)"#,
            options: [.caseInsensitive]
        )
    }()

    private static let bankBracketRegex: NSRegularExpression? = {
        try? NSRegularExpression(pattern: #"【([^】]+)】"#, options: [])
    }()

    func parse(_ rawText: String) -> Result<ParsedTransaction, ParseError> {
        let normalized = normalize(rawText)
        guard !normalized.isEmpty else {
            return .failure(.emptyInput)
        }

        let nsText = normalized as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)

        // 1. 尝试关键词规则匹配
        for rule in Self.rules {
            let matches = rule.regex.matches(in: normalized, options: [], range: fullRange)
            for match in matches {
                guard match.numberOfRanges >= 2 else { continue }
                let amountRange = match.range(at: 1)
                guard amountRange.location != NSNotFound else { continue }

                if isNearNoiseKeyword(in: nsText, amountRange: amountRange) {
                    continue
                }

                let amountString = nsText.substring(with: amountRange).replacingOccurrences(of: ",", with: "")
                guard let amount = Decimal(string: amountString), amount > 0 else {
                    continue
                }

                let (merchant, isBankFallback, hasExplicitMerchant) = extractMerchant(from: normalized)
                let category = classifyCategory(merchant: merchant, text: normalized, isBankFallback: isBankFallback)
                let status: ParseStatus = hasExplicitMerchant ? .confirmed : .pendingReview

                return .success(
                    ParsedTransaction(
                        type: rule.type,
                        amount: amount,
                        merchant: merchant,
                        category: category,
                        status: status
                    )
                )
            }
        }

        // 2. 兜底规则：无关键词匹配，但存在唯一非干扰金额
        if let amountRegex = Self.standaloneAmountRegex {
            let matches = amountRegex.matches(in: normalized, options: [], range: fullRange)
            let validAmounts: [Decimal] = matches.compactMap { match in
                let range = match.range(at: 1)
                guard range.location != NSNotFound else { return nil }
                if isNearNoiseKeyword(in: nsText, amountRange: range) {
                    return nil
                }
                let cleaned = nsText.substring(with: range).replacingOccurrences(of: ",", with: "")
                guard let value = Decimal(string: cleaned), value > 0 else { return nil }
                return value
            }

            if validAmounts.count == 1, let amount = validAmounts.first {
                return .success(
                    ParsedTransaction(
                        type: .expense,
                        amount: amount,
                        merchant: "未知商户",
                        category: "其他",
                        status: .pendingReview
                    )
                )
            }
        }

        return .failure(.amountNotFound)
    }

    static func dedupeKey(type: TransactionType, amount: Decimal, merchant: String, date: Date) -> String {
        let hourString = hourFormatter.string(from: date)
        let amountString = NSDecimalNumber(decimal: amount).stringValue
        return "\(type.rawValue)|\(amountString)|\(merchant)|\(hourString)"
    }

    static func dedupeKeys(type: TransactionType, amount: Decimal, merchant: String, date: Date) -> [String] {
        [
            dedupeKey(type: type, amount: amount, merchant: merchant, date: date),
            dedupeKey(type: type, amount: amount, merchant: merchant, date: date.addingTimeInterval(-3600)),
            dedupeKey(type: type, amount: amount, merchant: merchant, date: date.addingTimeInterval(3600))
        ]
    }

    private static let hourFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMddHH"
        return formatter
    }()

    private func normalize(_ input: String) -> String {
        let halfWidth = input.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? input
        let components = halfWidth.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        return components.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func isNearNoiseKeyword(in text: NSString, amountRange: NSRange) -> Bool {
        let lookbackLength = min(amountRange.location, 10)
        let prefixRange = NSRange(location: amountRange.location - lookbackLength, length: lookbackLength)
        let prefix = text.substring(with: prefixRange)

        // 只检查紧邻当前数字之前的非数字、非分隔符片段，避免被前一个数字的“尾号”误伤
        let boundaries = CharacterSet.decimalDigits.union(CharacterSet(charactersIn: "，。,.;；\n"))
        let localSegment: String
        if let lastBoundary = prefix.rangeOfCharacter(from: boundaries, options: .backwards) {
            localSegment = String(prefix[lastBoundary.upperBound...])
        } else {
            localSegment = prefix
        }

        return Self.noiseKeywords.contains { localSegment.contains($0) }
    }

    private func extractMerchant(from text: String) -> (merchant: String, isBankFallback: Bool, hasExplicitMerchant: Bool) {
        let nsText = text as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)

        if let regex = Self.merchantLabelRegex,
           let match = regex.firstMatch(in: text, options: [], range: fullRange) {
            for groupIndex in 1..<match.numberOfRanges {
                let range = match.range(at: groupIndex)
                if range.location != NSNotFound {
                    let value = nsText.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !value.isEmpty {
                        return (value, false, true)
                    }
                }
            }
        }

        if let bankRegex = Self.bankBracketRegex,
           let match = bankRegex.firstMatch(in: text, options: [], range: fullRange) {
            let range = match.range(at: 1)
            if range.location != NSNotFound {
                let bankName = nsText.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
                if !bankName.isEmpty {
                    return (bankName, true, true)
                }
            }
        }

        return ("未知商户", false, false)
    }

    private func classifyCategory(merchant: String, text: String, isBankFallback: Bool) -> String {
        let combined = "\(merchant) \(text)".lowercased()

        let diningKeywords = ["麦当劳", "肯德基", "星巴克", "starbucks", "mcdonald", "kfc", "外卖", "美团", "饿了么"]
        if diningKeywords.contains(where: { combined.contains($0) }) {
            return "餐饮"
        }

        let transportKeywords = ["滴滴", "地铁", "公交", "打车", "加油", "停车"]
        if transportKeywords.contains(where: { combined.contains($0) }) {
            return "交通"
        }

        let shoppingKeywords = ["淘宝", "京东", "拼多多", "超市", "便利店"]
        if shoppingKeywords.contains(where: { combined.contains($0) }) {
            return "购物"
        }

        let dailyKeywords = ["话费", "水电", "物业", "房租"]
        if dailyKeywords.contains(where: { combined.contains($0) }) {
            return "日常"
        }

        if isBankFallback {
            return "银行"
        }

        return "其他"
    }
}
