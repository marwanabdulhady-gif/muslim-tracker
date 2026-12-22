// The library is all parakeet.cpp; speech.map lists what the app calls.

namespace pk {
void set_num_threads(int n);
}

// parakeet.cpp takes 8 threads by default. They wait for each other in a busy
// loop, so on a phone, where some cores are slow or taken, that is many times
// slower than the two fast cores nearly every phone has.
[[maybe_unused]] static const bool threadsSet = (pk::set_num_threads(2), true);
