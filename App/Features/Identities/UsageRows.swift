import SwiftUI

struct UsageRows: View {
    let counts: Usage.Counts

    var body: some View {
        LabeledContent("Direct requests", value: counts.direct.formatted())
        LabeledContent("Bot requests", value: counts.bot.formatted())
        LabeledContent("Group replies", value: counts.group.formatted())
        if counts.channel > 0 { LabeledContent("Channel requests", value: counts.channel.formatted()) }
        if counts.tokens != nil { TokenRows(usage: counts.tokens) }
    }
}
