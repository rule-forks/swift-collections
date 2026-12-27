@inlinable
@inline(__always)
internal func _valid<Value>(_ found: Value?) -> Value {
    guard let found else { preconditionFailure("Invalid index") }
    return found
}
