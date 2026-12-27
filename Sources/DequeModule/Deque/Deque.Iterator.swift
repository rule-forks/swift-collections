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

import InternalCollectionsUtilities
public import Ownership

extension Deque: Swift.Sequence {
    // SAFETY: `_cursor` points into the storage that `_base` keeps alive. The storage of a deque that another value
    // holds is never changed in place, so the run stays where it is while the iterator lives.
    @frozen
    @safe
    public struct Iterator: IteratorProtocol {
        @usableFromInline
        internal let _base: Deque

        @usableFromInline
        internal var _offset: Int

        @usableFromInline
        internal var _cursor: UnsafePointer<Element>?

        @usableFromInline
        internal var _remaining: Int

        @inlinable
        internal init(_base: Deque, from offset: Int = 0) {
            self._base = _base
            self._offset = offset
            unsafe self._cursor = nil
            self._remaining = 0
        }

        @inlinable
        public mutating func next() -> Element? {
            if _remaining == 0 {
                guard _offset < _base.count else { return nil }
                _startNextRun()
            }
            let element = unsafe _cursor.unsafelyUnwrapped.pointee
            unsafe _cursor = _cursor.unsafelyUnwrapped + 1
            _remaining &-= 1
            return element
        }

        @inlinable
        internal mutating func _startNextRun() {
            guard let box = _base._box else { return }
            let run = unsafe box.value._storage._handle._runs(forOffsets: _offset..<_base.count).first
            unsafe _cursor = UnsafePointer(run.baseAddress)
            _remaining = run.count
            _offset += run.count
        }
    }

    @inlinable
    public func makeIterator() -> Iterator {
        Iterator(_base: self)
    }

    @inlinable
    public __consuming func _copyToContiguousArray() -> ContiguousArray<Element> {
        unsafe ContiguousArray(unsafeUninitializedCapacity: count) { target, count in
            count = unsafe _copyContents(initializing: target).1
        }
    }

    @inlinable
    @unsafe
    public __consuming func _copyContents(
        initializing target: UnsafeMutableBufferPointer<Element>
    ) -> (Iterator, UnsafeMutableBufferPointer<Element>.Index) {
        let copied = unsafe _box?.value._storage._handle.copyPrefix(into: target) ?? 0
        return (Iterator(_base: self, from: copied), copied)
    }

    @inlinable
    @unsafe
    public func withContiguousStorageIfAvailable<R>(
        _ body: (UnsafeBufferPointer<Element>) throws -> R
    ) rethrows -> R? {
        if let box = _box {
            return unsafe try box.value._storage._handle.withContiguousElements(body)
        }
        let empty = UniqueDeque<Element>()
        return unsafe try empty._storage._handle.withContiguousElements(body)
    }
}

// SAFETY: the pointer only reads storage that the iterator's own copy of the deque holds and no one changes, so the
// iterator may go wherever a `Sendable` deque may.
extension Deque.Iterator: @unchecked Sendable where Element: Sendable {}

extension Deque: RandomAccessCollection {
    public typealias Index = Int
    public typealias SubSequence = Slice<Self>
    public typealias Indices = Range<Int>

    @inlinable
    @inline(__always)
    public var count: Int { _box?.value.count ?? 0 }

    @inlinable
    @inline(__always)
    public var startIndex: Int { 0 }

    @inlinable
    @inline(__always)
    public var endIndex: Int { count }

    @inlinable
    @inline(__always)
    public var indices: Range<Int> { 0..<count }

    @inlinable
    @inline(__always)
    public func index(after i: Int) -> Int { i + 1 }

    @inlinable
    @inline(__always)
    public func formIndex(after i: inout Int) { i += 1 }

    @inlinable
    @inline(__always)
    public func index(before i: Int) -> Int { i - 1 }

    @inlinable
    @inline(__always)
    public func formIndex(before i: inout Int) { i -= 1 }

    @inlinable
    @inline(__always)
    public func index(_ i: Int, offsetBy distance: Int) -> Int { i + distance }

    @inlinable
    public func index(_ i: Int, offsetBy distance: Int, limitedBy limit: Int) -> Int? {
        let l = limit - i
        if distance > 0 ? l >= 0 && l < distance : l <= 0 && distance < l {
            return nil
        }
        return i + distance
    }

    @inlinable
    @inline(__always)
    public func distance(from start: Int, to end: Int) -> Int { end - start }

    @inlinable
    public subscript(index: Int) -> Element {
        get {
            guard let box = _box else { preconditionFailure("Index out of bounds") }
            return box.value[index]
        }
        @inline(__always)
        _modify {
            guard var box = _box.take() else { preconditionFailure("Index out of bounds") }
            defer { _box = box }
            yield &box.value[index]
        }
    }

    @inlinable
    public subscript(bounds: Range<Int>) -> Slice<Self> {
        get {
            precondition(bounds.lowerBound >= 0 && bounds.upperBound <= count, "Invalid bounds")
            return Slice(base: self, bounds: bounds)
        }
        set(source) {
            precondition(bounds.lowerBound >= 0 && bounds.upperBound <= count, "Invalid bounds")
            self.replaceSubrange(bounds, with: source)
        }
    }
}

extension Deque: MutableCollection {
    @inlinable
    public mutating func swapAt(_ i: Int, _ j: Int) {
        precondition(_box != nil, "Index out of bounds")
        _box?.value.swapAt(i, j)
    }

    @inlinable
    @unsafe
    public mutating func withContiguousMutableStorageIfAvailable<R>(
        _ body: (inout UnsafeMutableBufferPointer<Element>) throws -> R
    ) rethrows -> R? {
        if _box != nil {
            return unsafe try _box?.value._storage._handle.withContiguousMutableElements(body)
        }
        var empty = UniqueDeque<Element>()
        return unsafe try empty._storage._handle.withContiguousMutableElements(body)
    }

    @inlinable
    @unsafe
    public mutating func _withUnsafeMutableBufferPointerIfSupported<R>(
        _ body: (inout UnsafeMutableBufferPointer<Element>) throws -> R
    ) rethrows -> R? {
        unsafe try withContiguousMutableStorageIfAvailable(body)
    }
}

extension Deque: RangeReplaceableCollection {
    @inlinable
    public init() {
        self.init(minimumCapacity: 0)
    }

    @inlinable
    public mutating func reserveCapacity(_ minimumCapacity: Int) {
        if _box == nil {
            if minimumCapacity > 0 {
                self = Self(minimumCapacity: minimumCapacity)
            }
        } else if _box?.isUnique == true || capacity >= minimumCapacity {
            _box?.value.reserveCapacity(minimumCapacity)
        } else if let box = _box {
            self = Self(_storage: box.value.clone(capacity: minimumCapacity))
        }
    }

    @inlinable
    public mutating func replaceSubrange(
        _ subrange: Range<Int>,
        with newElements: __owned some Swift.Collection<Element>
    ) {
        precondition(subrange.lowerBound >= 0 && subrange.upperBound <= count, "Index range out of bounds")
        let newCount = newElements.count
        _makeRoom(for: Swift.max(0, newCount - subrange.count))
        _ = _box?.value._replaceSubrange(subrange, copyingCollection: newElements, newCount: newCount)
    }

    @inlinable
    public init(repeating repeatedValue: Element, count: Int) {
        self.init(_storage: UniqueDeque(repeating: repeatedValue, count: count))
    }

    @inlinable
    public init(_ elements: some Swift.Sequence<Element>) {
        self.init()
        self.append(contentsOf: elements)
    }

    @inlinable
    public init(_ elements: some Swift.Collection<Element>) {
        let count = elements.count
        var storage = UniqueDeque<Element>(minimumCapacity: count)
        _ = storage._insertCollection(at: 0, copying: elements, newCount: count)
        self.init(_storage: storage)
    }

    @inlinable
    public mutating func append(_ newElement: Element) {
        _makeRoom(for: 1)
        _box?.value.append(newElement)
    }

    @inlinable
    public mutating func append(contentsOf newElements: some Swift.Sequence<Element>) {
        _makeRoom(for: newElements.underestimatedCount)
        if _box == nil {
            var storage = UniqueDeque<Element>()
            storage.append(copying: newElements)
            self = Self(_storage: storage)
        } else {
            _box?.value.append(copying: newElements)
        }
    }

    @inlinable
    public mutating func append(contentsOf newElements: some Swift.Collection<Element>) {
        insert(contentsOf: newElements, at: count)
    }

    @inlinable
    public mutating func insert(_ newElement: Element, at index: Int) {
        precondition(index >= 0 && index <= count, "Index out of bounds")
        _makeRoom(for: 1)
        _box?.value.insert(newElement, at: index)
    }

    @inlinable
    public mutating func insert(contentsOf newElements: __owned some Swift.Collection<Element>, at index: Int) {
        precondition(index >= 0 && index <= count, "Index out of bounds")
        let newCount = newElements.count
        _makeRoom(for: newCount)
        _ = _box?.value._insertCollection(at: index, copying: newElements, newCount: newCount)
    }

    @inlinable
    @discardableResult
    public mutating func remove(at index: Int) -> Element {
        guard let element = _box?.value.remove(at: index) else { preconditionFailure("Index out of bounds") }
        return element
    }

    @inlinable
    public mutating func removeSubrange(_ bounds: Range<Int>) {
        guard _box != nil else {
            precondition(bounds.lowerBound == 0 && bounds.upperBound == 0, "Index range out of bounds")
            return
        }
        precondition(_box != nil || bounds == 0..<0, "Index range out of bounds")
        _box?.value.removeSubrange(bounds)
    }

    @inlinable
    public mutating func _customRemoveLast() -> Element? {
        precondition(!isEmpty, "Cannot remove last element of an empty Deque")
        return _box?.value.removeLast()
    }

    @inlinable
    public mutating func _customRemoveLast(_ n: Int) -> Bool {
        guard _box != nil else {
            precondition(n == 0, "Count out of range")
            return true
        }
        precondition(_box != nil || n == 0, "Count out of range")
        _box?.value.removeLast(n)
        return true
    }

    @inlinable
    @discardableResult
    public mutating func removeFirst() -> Element {
        precondition(!isEmpty, "Cannot remove first element of an empty Deque")
        guard let element = _box?.value.removeFirst() else { preconditionFailure("Cannot remove from empty Deque") }
        return element
    }

    @inlinable
    public mutating func removeFirst(_ n: Int) {
        guard _box != nil else {
            precondition(n == 0, "Count out of range")
            return
        }
        precondition(_box != nil || n == 0, "Count out of range")
        _box?.value.removeFirst(n)
    }

    @inlinable
    public mutating func removeAll(keepingCapacity keepCapacity: Bool = false) {
        if keepCapacity {
            _box?.value.removeAll()
        } else {
            self = Deque()
        }
    }
}
