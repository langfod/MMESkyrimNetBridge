#include "../include/MovementPlaybackPolicy.h"
#include "../include/ShoutTargeting.h"
#include <cassert>
#include <iostream>
using namespace MME::MovementPlayback;
int main()
{
    using MME::ShoutTargeting::InsideCone;
    assert(InsideCone(0, 100, 0, 15));
    assert(!InsideCone(0, -100, 0, 15));
    assert(!InsideCone(100, 0, 0, 15));
    assert(InsideCone(100, 0, 1.57079632679F, 15));
    assert(InsideCone(25.8819F, 96.5926F, 0, 15));
    assert(!InsideCone(30, 96, 0, 15));
    assert(!InsideCone(NAN, 100, 0, 15));
    assert(!HasMotion(0, 0, .05));
    assert(!HasMotion(.001F, 0, .05));
    assert(HasMotion(.1F, 0, .05)); // slow sneak
    assert(HasMotion(0, -20, .05)); // backwards/strafe
    assert(!HasMotion(10000, 0, .05)); // teleport
    assert(!HasMotion(10, 0, 0));
    assert(!HasMotion(10, 0, 1)); // stale sampling baseline
    assert(!HasMotion(NAN, 0, .05));
    assert(WantsSound(true, true, true, true, 10, 0, 11));
    assert(!WantsSound(true, true, true, false, 10, 10, 11)); // stale direction bits
    assert(!WantsSound(true, true, false, true, 10, 10, 11)); // externally pushed actor
    assert(!WantsSound(false, true, true, true, 10, 10, 11)); // lifecycle cleanup
    assert(!WantsSound(true, true, true, true, 11, 11, 11)); // lost Papyrus renewal
    assert(WantsSound(true, false, false, false, 10.8, 10, 11)); // event-only hold
    assert(!WantsSound(true, false, true, true, 10.86, 10, 11)); // missed stop expires
    assert(!WantsSound(true, false, true, true, 10, -1e20, 11)); // no step, no start
    assert(WantsSound(true, false, false, false, 10.9, 10.5, 11)); // renewed step
    for (int base : {0, 2}) {
        for (bool run : {false, true}) {
            for (bool sprint : {false, true}) {
                assert(Route(base, run, sprint, true) == base);
                const int expected = sprint ? base + 1 : (run ? (base == 0 ? 4 : 5) : base);
                assert(Route(base, run, sprint, false) == expected);
                assert(expected >= 0 && expected < 6);
            }
        }
    }
    assert(Route(6, false, false, false) == 6);
    assert(Route(6, true, false, false) == 7);
    assert(Route(6, true, true, false) == 8);
    assert(Route(6, true, true, true) == 6);
    std::cout << "PASS: native movement lifecycle and all 16 pace/family combinations\n";
}
