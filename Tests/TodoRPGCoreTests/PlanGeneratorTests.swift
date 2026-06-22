import Foundation
import Testing
@testable import TodoRPGCore

struct PlanGeneratorTests {
    @Test func turnsNaturalChineseIntoStructuredTasks() async throws {
        let generator = HeuristicPlanGenerator()
        let draft = try await generator.generatePlan(
            from: "今天必须完成周报，然后健身 45 分钟，还要买牛奶",
            for: Date(timeIntervalSince1970: 1_700_000_000)
        )

        #expect(draft.tasks.count == 3)
        #expect(draft.tasks[0].priority == .urgent)
        #expect(draft.tasks[1].dimension == .fitness)
        #expect(draft.tasks[1].estimatedMinutes == 45)
        #expect(draft.tasks[2].dimension == .life)
        #expect(draft.tasks.allSatisfy { $0.source == .ai })
    }

    @Test func emptyInputFailsWithoutInventingTasks() async {
        let generator = HeuristicPlanGenerator()
        await #expect(throws: PlanGenerationError.emptyInput) {
            try await generator.generatePlan(from: "   ", for: .now)
        }
    }
}
