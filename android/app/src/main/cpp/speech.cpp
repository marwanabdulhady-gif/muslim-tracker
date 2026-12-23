// The library is all parakeet.cpp; speech.map lists what the app calls.

namespace pk {
void set_num_threads(int n);
}

// parakeet.cpp takes 8 threads by default. They wait for each other in a busy
// loop, so when the phone's cores are taken even two are several times slower
// than one. One is quick enough: the model is small.
[[maybe_unused]] static const bool threadsSet = (pk::set_num_threads(1), true);
