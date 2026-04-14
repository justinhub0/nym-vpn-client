import ComposableArchitecture
import MessageModels
import SwiftUI
import UIComponents
import Utils

extension View {
    public func snackbar<Value>(
        unwrapping value: Binding<Value?>,
        snackbar: (Value) -> SnackBarMessage
    ) -> some View {
        self.snackbar(
            isDisplayed: Binding(
                get: { value.wrappedValue != nil },
                set: { isDisplayed in
                    if !isDisplayed {
                        value.wrappedValue = nil
                    }
                }
            ),
            message: value.wrappedValue.map(snackbar) ?? SnackBarMessage(
                text: "",
                style: .info,
                priority: .normal
            )
        )
    }
    
    public func snackbar<Enum, Case>(
        unwrapping enum: Binding<Enum?>,
        case casePath: AnyCasePath<Enum, Case>,
        snackbar: @escaping (Case) -> SnackBarMessage,
    ) -> some View {
        self.snackbar(
            unwrapping: `enum`.case(casePath),
            snackbar: snackbar
        )
    }
}
