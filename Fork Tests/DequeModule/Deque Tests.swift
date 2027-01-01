import DequeModule
import Testing

@Suite
struct `Deque Tests` {

    #if !os(Android)
        @Test
        func `the most elements that fit in the address space are a capacity`() async {
            await #expect(processExitsWith: .success) {
                _ = _UnsafeDequeHandle<Int>._capacity(Int.max / MemoryLayout<Int>.stride)
            }
        }

        @Test
        func `a capacity of one element more stops the process`() async {
            await #expect(processExitsWith: .failure) {
                _ = _UnsafeDequeHandle<Int>._capacity(Int.max / MemoryLayout<Int>.stride + 1)
            }
        }

        @Test
        func `a deque of one element more than fits stops the process`() async {
            await #expect(processExitsWith: .failure) {
                _ = RigidDeque<Int>(capacity: Int.max / MemoryLayout<Int>.stride + 1)
            }
        }
    #endif
}
