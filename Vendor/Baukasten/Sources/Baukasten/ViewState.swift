import SwiftUI

/// Speicher hinter `ViewState`
public final class StateBox<Value>: ObservableObject {
    @Published public var value: Value
    public init(_ value: Value) { self.value = value }
}

/// Ersatz für @State: Im aktuellen SDK ist @State ein Makro, dessen Plugin nur mit Xcode
/// mitkommt. Dieser Wrapper speichert den Wert über @StateObject und braucht kein Makro.
@propertyWrapper
public struct ViewState<Value>: DynamicProperty {
    @StateObject private var box: StateBox<Value>

    public init(wrappedValue: Value) { _box = StateObject(wrappedValue: StateBox(wrappedValue)) }

    public var wrappedValue: Value {
        get { box.value }
        nonmutating set { box.value = newValue }
    }

    public var projectedValue: Binding<Value> {
        Binding(get: { box.value }, set: { box.value = $0 })
    }
}
