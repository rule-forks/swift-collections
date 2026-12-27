// ===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2021 - 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
// ===----------------------------------------------------------------------===//

// Changed by rule-forks from the original. The changes are in the history of this repository.

public import Ownership

@frozen
public struct Deque<Element> {
    @usableFromInline
    internal var _box: Ownership.Box<UniqueDeque<Element>>?

    @inlinable
    internal init(_storage: consuming UniqueDeque<Element>) {
        if _storage.capacity == 0 {
            self._box = nil
        } else {
            self._box = Ownership.Box(deque: _storage)
        }
    }

    @inlinable
    public init(minimumCapacity: Int) {
        self.init(_storage: UniqueDeque(minimumCapacity: minimumCapacity))
    }
}

extension Deque: Sendable where Element: Sendable {}

extension Ownership.Box where Value: ~Copyable {
    @inlinable
    internal init<Element>(deque: consuming Value) where Value == UniqueDeque<Element> {
        self.init(deque, strategy: Deque<Element>.Cloning.self)
    }
}

extension UniqueDeque {
    @inlinable
    internal func _copy() -> Self {
        Self(_storage: RigidDeque(_handle: _storage._handle.allocateCopy()))
    }
}

extension Deque {
    @inlinable
    internal var capacity: Int { _box?.value.capacity ?? 0 }

    @inlinable
    internal mutating func _makeRoom(for newCount: Int) {
        switch _box?.isUnique {
        case nil:
            if newCount > 0 {
                self = Self(minimumCapacity: newCount)
            }

        case true?:
            _box?.value._ensureFreeCapacity(newCount)

        case false?:
            if let box = _box {
                if box.value.freeCapacity >= newCount {
                    _box?.unshare()
                } else {
                    let capacity = box.value._grow(freeCapacity: newCount)
                    self = Self(_storage: box.value.clone(capacity: capacity))
                }
            }
        }
    }
}
