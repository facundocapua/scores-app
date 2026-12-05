import ActivityKit
import SwiftUI
import WidgetKit

/// The score of the Match in progress, on the Lock Screen and in the Dynamic Island.
struct MatchLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MatchActivityAttributes.self) { context in
            let world = ActivityWorld(kind: context.attributes.kind)
            Scoreboard(state: context.state, world: world)
                .padding(16)
                .activityBackgroundTint(world.background)
                .activitySystemActionForegroundColor(world.ink)
        } dynamicIsland: { context in
            let world = ActivityWorld(kind: context.attributes.kind)
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    Scoreboard(state: state, world: world)
                        .padding(.top, 4)
                }
            } compactLeading: {
                if state.rows.count == 2 {
                    Text(state.rows[0].score)
                        .font(world.display(16, relativeTo: .body))
                        .foregroundStyle(state.leaders == [0] ? world.accent : world.ink)
                } else {
                    Image(systemName: world.symbol).foregroundStyle(world.accent)
                }
            } compactTrailing: {
                if state.rows.count == 2 {
                    Text(state.rows[1].score)
                        .font(world.display(16, relativeTo: .body))
                        .foregroundStyle(state.leaders == [1] ? world.accent : world.ink)
                } else if let leader = state.leaders.first {
                    Text(state.rows[leader].score)
                        .font(world.display(16, relativeTo: .body))
                        .foregroundStyle(world.accent)
                } else if let turn = state.turnName {
                    Text(turn).font(.caption.bold()).foregroundStyle(world.accent)
                }
            } minimal: {
                Image(systemName: world.symbol).foregroundStyle(world.accent)
            }
            .keylineTint(world.accent)
        }
    }
}

/// What the Lock Screen and the expanded Island show: the title, who rolls (Generala) and the
/// scores. With one or two Participants it is two big numbers; up to four, a list; with more,
/// the leader and "y 5 más", so six long names never turn the activity into a wall of text.
private struct Scoreboard: View {
    var state: MatchActivityAttributes.ContentState
    var world: ActivityWorld

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if state.rows.count <= 2 {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(state.rows.indices, id: \.self) { index in
                        column(index)
                    }
                }
            } else if state.usesList {
                VStack(spacing: 6) {
                    ForEach(state.rows.indices, id: \.self) { index in
                        row(index)
                    }
                }
            } else {
                compact
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var header: some View {
        HStack {
            Text(state.title)
                .font(world.display(17, relativeTo: .headline))
                .foregroundStyle(world.ink)
            Spacer(minLength: 8)
            if let turn = state.turnName {
                Text("Tira \(turn)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(world.accent)
            }
        }
    }

    private func isLeader(_ index: Int) -> Bool { state.leaders.contains(index) }

    private func column(_ index: Int) -> some View {
        let leader = isLeader(index)
        return VStack(alignment: .leading, spacing: 2) {
            Text(state.rows[index].name)
                .font(.subheadline.weight(leader ? .bold : .regular))
                .foregroundStyle(leader ? world.ink : world.dim)
                .lineLimit(1)
            Text(state.rows[index].score)
                .font(world.display(leader ? 44 : 36))
                .foregroundStyle(leader ? world.accent : world.dim)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ index: Int) -> some View {
        let leader = isLeader(index)
        return HStack {
            if leader { Image(systemName: "star.fill").font(.caption).foregroundStyle(world.accent) }
            Text(state.rows[index].name)
                .font(.body.weight(leader ? .bold : .regular))
                .foregroundStyle(leader ? world.ink : world.dim)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(state.rows[index].score)
                .font(world.display(22, relativeTo: .title3))
                .foregroundStyle(leader ? world.accent : world.dim)
                .lineLimit(1)
        }
    }

    private var compact: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.headline)
                .font(world.display(24, relativeTo: .title2))
                .foregroundStyle(world.accent)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            if let others = state.othersCount {
                Text("y \(others) más")
                    .font(.subheadline)
                    .foregroundStyle(world.dim)
            }
        }
    }

    /// Every score, for VoiceOver, whatever the layout shows.
    private var spoken: String {
        let scores = state.rows.map { "\($0.name) \($0.score)" }.joined(separator: ", ")
        return [state.title, state.turnName.map { "Tira \($0)" }, scores]
            .compactMap { $0 }.joined(separator: ". ")
    }
}
