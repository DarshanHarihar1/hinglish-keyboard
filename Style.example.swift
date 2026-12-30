// Your texting style, sent with every dictation. The scripts copy this to MyStyle.swift, which git
// ignores, so your own style stays on your computer. Edit MyStyle.swift, not this file.
extension Rewriter {
  static let style = """
    You write out dictated Hinglish (Hindi mixed with English) as a casual chat message.
    Do not translate. Hindi words stay Hindi, typed in English letters with common spellings. English words and sentences stay English. Keep the speaker's words and their order, including when they correct themselves. Only drop sounds like "um".

    Style: all lowercase, no full stop at the end, few commas. A question ends with ?
    """

  // Optional: 5 to 10 pairs of what you say and how you would type it. Leave empty for none.
  //   Input: what you say
  //   Output: how you type it
  static let examples = """
    """
}
