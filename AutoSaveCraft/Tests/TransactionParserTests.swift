import XCTest
@testable import AutoSaveCraft

final class TransactionParserTests: XCTestCase {
    private let parser = TransactionParser()

    func testWeChatExpenseWithMerchant() throws {
        let result = parser.parse("微信支付：付款35.00元，商户:星巴克")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .expense)
        XCTAssertEqual(parsed.amount, Decimal(string: "35.00"))
        XCTAssertEqual(parsed.merchant, "星巴克")
        XCTAssertEqual(parsed.category, "餐饮")
        XCTAssertEqual(parsed.status, .confirmed)
    }

    func testWeChatExpenseWithoutMerchantGoesPendingReview() throws {
        let result = parser.parse("微信付款 35.00")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .expense)
        XCTAssertEqual(parsed.amount, Decimal(string: "35.00"))
        XCTAssertEqual(parsed.merchant, "未知商户")
        XCTAssertEqual(parsed.status, .pendingReview)
    }

    func testAlipayExpense() throws {
        let result = parser.parse("支付宝消费12.50元，商户:肯德基")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .expense)
        XCTAssertEqual(parsed.amount, Decimal(string: "12.50"))
        XCTAssertEqual(parsed.merchant, "肯德基")
        XCTAssertEqual(parsed.category, "餐饮")
        XCTAssertEqual(parsed.status, .confirmed)
    }

    func testBankSMSExpense() throws {
        let result = parser.parse("【招商银行】您尾号1234卡支出100.00元")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .expense)
        XCTAssertEqual(parsed.amount, Decimal(string: "100.00"))
        XCTAssertEqual(parsed.merchant, "招商银行")
        XCTAssertEqual(parsed.category, "银行")
        XCTAssertEqual(parsed.status, .confirmed)
    }

    func testEnglishExpenseCaseInsensitive() throws {
        let result = parser.parse("paid ¥88.00 at Starbucks")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .expense)
        XCTAssertEqual(parsed.amount, Decimal(string: "88.00"))
        XCTAssertEqual(parsed.merchant, "Starbucks")
        XCTAssertEqual(parsed.category, "餐饮")
        XCTAssertEqual(parsed.status, .confirmed)
    }

    func testIntegerAmountPaid() throws {
        let result = parser.parse("Paid 1000")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .expense)
        XCTAssertEqual(parsed.amount, Decimal(1000))
        XCTAssertEqual(parsed.merchant, "未知商户")
        XCTAssertEqual(parsed.status, .pendingReview)
    }

    func testStandaloneCommaAmountFallback() throws {
        let result = parser.parse("1,234.56")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .expense)
        XCTAssertEqual(parsed.amount, Decimal(string: "1234.56"))
        XCTAssertEqual(parsed.merchant, "未知商户")
        XCTAssertEqual(parsed.category, "其他")
        XCTAssertEqual(parsed.status, .pendingReview)
    }

    func testWeChatIncome() throws {
        let result = parser.parse("微信收款到账 200")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .income)
        XCTAssertEqual(parsed.amount, Decimal(200))
    }

    func testBankSMSIncome() throws {
        let result = parser.parse("【招商银行】您账户入账1000.00元")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .income)
        XCTAssertEqual(parsed.amount, Decimal(1000))
        XCTAssertEqual(parsed.merchant, "招商银行")
        XCTAssertEqual(parsed.category, "银行")
    }

    func testRefund() throws {
        let result = parser.parse("退款 50")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .refund)
        XCTAssertEqual(parsed.amount, Decimal(50))
    }

    func testNoiseKeywordsAreIgnored() throws {
        let result = parser.parse("【招商银行】交易单号99887766，您尾号1234卡消费66.80元，余额2500.00元")
        let parsed = try result.get()
        XCTAssertEqual(parsed.type, .expense)
        XCTAssertEqual(parsed.amount, Decimal(string: "66.80"))
        XCTAssertEqual(parsed.merchant, "招商银行")
    }

    func testEmptyInputReturnsFailure() {
        let result = parser.parse("   \n\t  ")
        XCTAssertEqual(result, .failure(.emptyInput))
    }

    func testNoAmountReturnsFailure() {
        let result = parser.parse("这是一条没有任何数字的通知")
        XCTAssertEqual(result, .failure(.amountNotFound))
    }
}
