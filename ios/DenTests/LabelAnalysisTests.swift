import XCTest
import UIKit
@testable import Den

final class LabelAnalysisTests: XCTestCase {
    @MainActor
    func testVisionReadsPrintedLabel() async throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 700)).image { context in
            UIColor.white.setFill(); context.fill(CGRect(x: 0, y: 0, width: 1200, height: 700))
            ("SAMPLE CAT FOOD\nTuna wet food\nAdult cats" as NSString).draw(in: CGRect(x: 60, y: 80, width: 1080, height: 500), withAttributes: [.font: UIFont.systemFont(ofSize: 64), .foregroundColor: UIColor.black])
        }
        let data = try XCTUnwrap(image.pngData())
        let text = try await LabelAnalysisService().recognizeText(data: data, isPDF: false)
        XCTAssertTrue(text.localizedCaseInsensitiveContains("SAMPLE CAT FOOD"))
        XCTAssertTrue(text.localizedCaseInsensitiveContains("Tuna"))
    }
    func testUnreadableInputDoesNotInventProduct() async {
        do {
            _ = try await LabelAnalysisService().recognizeText(data: Data("not an image".utf8), isPDF: false)
            XCTFail("Invalid image should fail")
        } catch { XCTAssertTrue(error is LabelScanError) }
    }
    func testPackagingNeverDefaultsPatientDose() {
        let source = "Example medicine 50 mg tablet. Give 1 tablet daily."
        let product = LabelProduct(name: "Example medicine", detail: "50 mg", form: "tablet", directions: "Give 1 tablet daily.")
        let result = LabelAnalysisService.grounded(product, in: source, source: .medication)
        XCTAssertEqual(result.name, "Example medicine")
        XCTAssertEqual(result.detail, "50 mg")
        XCTAssertTrue(result.directions.isEmpty)
    }
    func testPrescriptionDirectionsMustMatchIncludingDecimals() {
        let source = "Example medicine\n50 mg/ml\nGive 0.5 ml twice daily"
        var product = LabelProduct(name: "Example medicine", detail: "50 mg/ml", form: "liquid", directions: "Give 5 ml twice daily")
        XCTAssertTrue(LabelAnalysisService.grounded(product, in: source, source: .prescription).directions.isEmpty)
        product.directions = "Give 0.5 ml twice daily"
        let result = LabelAnalysisService.grounded(product, in: source, source: .prescription)
        XCTAssertEqual(result.directions, product.directions)
        XCTAssertTrue(result.form.isEmpty)
    }
    func testDoseCannotLoseDecimalOrComeFromPackageStrength() {
        let source = "Example medicine 50 mg/ml. Give 0.5 ml twice daily"
        var product = LabelProduct(name: "Example medicine", detail: "50 mg/ml", form: "", directions: "Give 0.5 ml twice daily", amount: "5", unit: "ml")
        XCTAssertTrue(LabelAnalysisService.grounded(product, in: source, source: .prescription).amount.isEmpty)
        product.amount = "0.5"
        XCTAssertEqual(LabelAnalysisService.grounded(product, in: source, source: .prescription).amount, "0.5")
        XCTAssertTrue(LabelAnalysisService.grounded(product, in: source, source: .medication).amount.isEmpty)
        product.amount = "50"; product.unit = "mg/ml"
        XCTAssertTrue(LabelAnalysisService.grounded(product, in: source, source: .prescription).amount.isEmpty)
    }
    func testUnrelatedProductAndInventedDetailsAreRejected() {
        let product = LabelProduct(name: "Invented food", detail: "Chicken", form: "wet food", directions: "Feed 50 g")
        let result = LabelAnalysisService.grounded(product, in: "Known food Tuna", source: .food)
        XCTAssertTrue(result.name.isEmpty)
        XCTAssertTrue(result.detail.isEmpty)
        XCTAssertTrue(result.directions.isEmpty)
    }
    func testLegacyMedicationWithoutScanFieldsDecodes() throws {
        let course = MedicationCourse(catID: UUID(), name: "Existing", instructions: "Existing directions")
        let decoded = try JSONDecoder().decode(MedicationCourse.self, from: JSONEncoder().encode(course))
        XCTAssertNil(decoded.labelDetail)
        XCTAssertNil(decoded.form)
        XCTAssertNil(decoded.sourceText)
        XCTAssertEqual(decoded.instructions, course.instructions)
    }
    @MainActor
    func testDietHistoryPersistsWithoutClaimingEatingAndSupportsUndo() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "household.json")
        let store = CareStore(fileURL: url)
        let cat = try XCTUnwrap(store.data.cats.first)
        let priorMeal = store.lastMeal(for: cat.id)
        let first = CareRecord(occurredAt: Date().addingTimeInterval(-3600), kind: .dietChange, title: "Introducing: Food A", details: "Wet food", catIDs: [cat.id], originalText: "Food A")
        XCTAssertTrue(store.add(first))
        let second = CareRecord(kind: .dietChange, title: "Switching: Food B", details: "From: Food A", catIDs: [cat.id])
        XCTAssertTrue(store.add(second))
        let reloaded = CareStore(fileURL: url)
        XCTAssertEqual(reloaded.records.filter { $0.kind == .dietChange }.map(\.id), [second.id, first.id])
        XCTAssertEqual(reloaded.lastMeal(for: cat.id)?.id, priorMeal?.id)
        XCTAssertEqual(reloaded.records.first { $0.id == first.id }?.originalText, "Food A")
        store.undoReceipt()
        XCTAssertEqual(store.records.filter { $0.kind == .dietChange }.map(\.id), [first.id])
    }
}
