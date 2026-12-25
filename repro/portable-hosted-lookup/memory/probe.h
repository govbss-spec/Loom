#include <malloc.h>
#include <stdint.h>
typedef struct { uint64_t in_heap; uint64_t mapped; } ProbeBytes;
static inline ProbeBytes retained_bytes(void) {
    struct mallinfo2 a = mallinfo2();
    return (ProbeBytes) {a.uordblks, a.hblkhd};
}
