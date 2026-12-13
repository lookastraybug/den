import SwiftUI

/// A household snapshot with cat-specific context and reversible shortcuts.
struct DayOverviewCard: View {
    let overview: DayOverview
    let date: Date
    let openCat: (Cat) -> Void
    var checkIn: (Cat, UUID?) -> Void = { _, _ in }
    var openIssue: (UUID) -> Void = { _ in }
    var addCat: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAll = false

    private var cats: [DayOverview.MealSnapshot] {
        // Keep household order within each group; pending follow-ups come first.
        overview.meals.filter { !$0.pendingIssueIDs.isEmpty }
            + overview.meals.filter { $0.pendingIssueIDs.isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DenRhythm.related) {
            HStack {
                Text("At a glance").font(.denCaption).foregroundStyle(.secondary)
                Spacer()
                if cats.count > 2 {
                    Button(showAll ? "Show less" : "All \(cats.count) cats") {
                        withAnimation(reduceMotion ? nil : DenMotion.standard) { showAll.toggle() }
                    }
                    .font(.denLabel).frame(minHeight: 44)
                }
            }

            if cats.isEmpty {
                Text("Add a cat to see their care updates here.")
                    .font(.denBody).foregroundStyle(.secondary)
                DenButton(title: "Add a cat", hierarchy: .quiet, size: .compact, action: addCat)
            } else {
                let visible = showAll ? cats : Array(cats.prefix(2))
                LazyVGrid(columns: statusColumns, spacing: DenRhythm.group) {
                    ForEach(visible) { snapshot in
                        statusTile(snapshot)
                    }
                }
                let hiddenPending = cats.dropFirst(2).filter { !$0.pendingIssueIDs.isEmpty }.count
                if !showAll && hiddenPending > 0 {
                    Text("\(hiddenPending) more \(hiddenPending == 1 ? "cat has" : "cats have") check-ins to do")
                        .font(.denCaption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(DenSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .denCard(DenTheme.surface, radius: DenRadius.lg)
    }

    private var statusColumns: [GridItem] {
        if typeSize.isAccessibilitySize {
            [GridItem(.flexible())]
        } else {
            [GridItem(.flexible(), spacing: DenSpacing.xs), GridItem(.flexible())]
        }
    }

    private func statusTile(_ snapshot: DayOverview.MealSnapshot) -> some View {
        let issue = snapshot.issues.first
        let pending = issue.map { snapshot.pendingIssueIDs.contains($0.id) } ?? false
        let kind = statusKind(issue: issue, pending: pending)

        return CatStatusTileLabel(
            cat: snapshot.cat,
            kind: kind,
            title: statusTitle(issue: issue, pending: pending),
            value: statusValue(snapshot, issue: issue),
            usesCompactHeight: !typeSize.isAccessibilitySize
        )
        .onTapGesture { activate(snapshot, issue: issue, pending: pending) }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(accessibilityLabel(snapshot, issue: issue, pending: pending))
        .accessibilityHint(issue == nil ? "Opens \(snapshot.cat.name)’s profile" : pending ? "Starts the check-in" : "Opens the concern")
        .accessibilityAction { activate(snapshot, issue: issue, pending: pending) }
        .accessibilityIdentifier("status-\(snapshot.cat.name)")
    }

    private func activate(_ snapshot: DayOverview.MealSnapshot, issue: HealthIssue?, pending: Bool) {
        if let issue {
            if pending { checkIn(snapshot.cat, issue.id) }
            else { openIssue(issue.id) }
        } else {
            openCat(snapshot.cat)
        }
    }

    private func statusTitle(issue: HealthIssue?, pending: Bool) -> String {
        guard issue != nil else { return "Last meal" }
        return pending ? "Check-in due" : "Following"
    }

    private func statusKind(issue: HealthIssue?, pending: Bool) -> CareKind {
        guard issue != nil else { return .food }
        return pending ? .checkIn : .observation
    }

    private func statusValue(_ snapshot: DayOverview.MealSnapshot, issue: HealthIssue?) -> String {
        if let issue { return issue.title }
        return snapshot.date == nil ? "No meal logged" : snapshot.label(relativeTo: date)
    }

    private func accessibilityLabel(_ snapshot: DayOverview.MealSnapshot, issue: HealthIssue?, pending: Bool) -> String {
        if let issue {
            return "\(statusTitle(issue: issue, pending: pending)), \(issue.title), \(snapshot.cat.name)"
        }
        return "Last meal for \(snapshot.cat.name), \(statusValue(snapshot, issue: nil))"
    }
}

private struct CatStatusTileLabel: View {
    let cat: Cat
    let kind: CareKind
    let title: String
    let value: String
    let usesCompactHeight: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DenRhythm.group) {
            HStack(alignment: .top) {
                DenGlyph(icon: kind.denIcon, style: .category, color: kind.denColors.ink)
                    .frame(width: 44, height: 44, alignment: .leading)
                Spacer(minLength: DenSpacing.xs)
                DenGlyph(icon: .forward, style: .navigation, color: .secondary)
                    .padding(.top, DenSpacing.xxs)
            }

            VStack(alignment: .leading, spacing: DenRhythm.detail) {
                Text(title).font(.denTitle).foregroundStyle(.primary)
                Text(value)
                    .font(.denBody)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: DenSpacing.xs) {
                CatAvatar(cat: cat, size: 24).accessibilityHidden(true)
                Text(cat.name)
                    .font(.denCaption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, DenSpacing.xs)
        .padding(.horizontal, DenSpacing.xxs)
        .frame(maxWidth: .infinity, minHeight: usesCompactHeight ? 180 : nil, alignment: .topLeading)
        .contentShape(Rectangle())
    }
}

/// The briefing lives behind the foreground page, independently of cat status.
struct DayBriefingView: View {
    let overview: DayOverview
    let date: Date
    var close: () -> Void
    var scrollToCare: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DenRhythm.group) {
            HStack {
                Text(date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.denBody)
                    .foregroundStyle(DenTheme.briefingSecondary)
                Spacer(minLength: DenSpacing.xs)
                Button(action: close) {
                    DenGlyph(icon: .collapse, style: .navigation, color: DenTheme.briefingAccent)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Hide summary")
            }
            Text(overview.greeting)
                .font(.denDisplay)
                .foregroundStyle(DenTheme.briefingPrimary)
            Text(narrative)
                .font(.denDisplay)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .tint(DenTheme.briefingAccent)
                .environment(\.openURL, OpenURLAction { url in
                    guard url.scheme == "den-summary", let index = Int(url.lastPathComponent),
                          overview.phrases.indices.contains(index),
                          let target = overview.phrases[index].scrollTarget else { return .discarded }
                    scrollToCare(target)
                    return .handled
                })
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DenSpacing.lg)
        .padding(.vertical, DenRhythm.section)
        .accessibilityIdentifier("day-summary")
    }

    private var narrative: AttributedString {
        overview.phrases.enumerated().reduce(into: AttributedString()) { text, entry in
            let (index, phrase) = entry
            var part = AttributedString(phrase.text)
            part.foregroundColor = phrase.emphasized ? DenTheme.briefingAccent : DenTheme.briefingPrimary
            if phrase.scrollTarget != nil {
                part.link = URL(string: "den-summary://care/\(index)")
                part.underlineStyle = Text.LineStyle(pattern: .solid, color: .clear)
            }
            text.append(part)
        }
    }

}
#Preview("Cat status") {
    DayOverviewCard(overview: BriefingPreview.overview, date: BriefingPreview.date, openCat: { _ in })
        .padding()
        .background(DenTheme.background)
}

#Preview("Dark briefing") {
    DayBriefingView(overview: BriefingPreview.overview, date: BriefingPreview.date, close: {}, scrollToCare: { _ in })
        .frame(maxHeight: .infinity, alignment: .top)
        .background(DenTheme.briefingBackground)
}

#Preview("Dark briefing · large text") {
    ScrollView {
        DayBriefingView(overview: BriefingPreview.overview, date: BriefingPreview.date, close: {}, scrollToCare: { _ in })
    }
    .background(DenTheme.briefingBackground)
    .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Daily briefing · no records") {
    DayOverviewCard(
        overview: DayOverview(
            greeting: "Good morning.",
            phrases: [.init(text: "There’s no care scheduled today.")],
            meals: BriefingPreview.overview.meals.map { .init(cat: $0.cat, date: nil) }
        ),
        date: BriefingPreview.date,
        openCat: { _ in }
    )
    .padding()
    .background(DenTheme.background)
}

#Preview("Household sizes · 0, 1, 3, 4") {
    ScrollView {
        VStack(spacing: DenRhythm.section) {
            ForEach([0, 1, 3, 4], id: \.self) { count in
                DayOverviewCard(overview: BriefingPreview.household(count), date: BriefingPreview.date, openCat: { _ in })
            }
        }.padding()
    }.background(DenTheme.background)
}

#Preview("Four cats · largest text") {
    ScrollView {
        DayOverviewCard(overview: BriefingPreview.household(4), date: BriefingPreview.date, openCat: { _ in })
            .padding()
    }
    .background(DenTheme.background)
    .environment(\.dynamicTypeSize, .accessibility5)
}

private enum BriefingPreview {
    static func household(_ count: Int) -> DayOverview {
        let names = ["Kaddu", "Imli", "Professor Whiskers", "Mochi"]
        return DayOverview(
            greeting: "Good morning.",
            phrases: [.init(text: count == 0 ? "Add a cat to start planning their care." : "Your cats’ care updates will appear here.")],
            meals: names.prefix(count).enumerated().map { index, name in
                .init(cat: Cat(name: name, birthday: date, colorIndex: index),
                      date: index.isMultiple(of: 2) ? date.addingTimeInterval(-900) : nil)
            }
        )
    }

    static let date = Date(timeIntervalSince1970: 1_789_742_700)
    static let overview = DayOverview(
        greeting: "Good evening.",
        phrases: [
            .init(text: "Kaddu and Imli", emphasized: true),
            .init(text: " have both eaten. Today’s plan still includes "),
            .init(text: "probiotic and immunity supplements", emphasized: true),
            .init(text: ", "),
            .init(text: "litter cleaning", emphasized: true),
            .init(text: " and "),
            .init(text: "a check-in on Kaddu’s loose stool", emphasized: true),
            .init(text: ".")
        ],
        meals: [
            .init(cat: Cat(name: "Kaddu", birthday: date), date: date.addingTimeInterval(-900)),
            .init(cat: Cat(name: "Imli", birthday: date, colorIndex: 1), date: date.addingTimeInterval(-900))
        ]
    )
}
