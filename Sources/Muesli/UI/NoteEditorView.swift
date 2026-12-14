import SwiftUI

struct NoteEditorView: View {
  @Binding var text: String
  let placeholder: String
  var fontSize: CGFloat = 15.5

  var body: some View {
    ZStack(alignment: .topLeading) {
      if text.isEmpty {
        Text(placeholder)
          .foregroundStyle(.tertiary)
          .padding(.leading, 5)
          .padding(.top, 1)
          .allowsHitTesting(false)
      }
      TextEditor(text: $text)
        .scrollContentBackground(.hidden)
    }
    .font(.system(size: fontSize))
    .lineSpacing(5)
  }
}
