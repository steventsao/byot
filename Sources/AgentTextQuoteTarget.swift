import Foundation

/// Where "Quote in reply" (#137) sends text: the whole reply from its menu,
/// or just the selection from Select text.
@MainActor
protocol AgentTextQuoteTarget: AnyObject {
    func quoteInReply(_ text: String)
}
