import SwiftUI
import AutoSortCore

extension View {
    func presentedErrorAlert(_ model: AppModel) -> some View {
        alert(
            model.presentedError?.title ?? "Something went wrong",
            isPresented: Binding(
                get: { model.presentedError != nil },
                set: { if !$0 { model.presentedError = nil } }
            ),
            presenting: model.presentedError
        ) { _ in
            Button("OK", role: .cancel) { model.presentedError = nil }
        } message: { error in
            if let recovery = error.recovery {
                Text("\(error.message)\n\n\(recovery)")
            } else {
                Text(error.message)
            }
        }
    }
}
