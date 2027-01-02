// What the app calls to write out Arabic speech with Cohere Transcribe.
#include "cohere.h"
#include "ggml.h"

#include <cstdio>
#include <cstdlib>
#if defined(__aarch64__)
#include <asm/hwcap.h>
#include <sys/auxv.h>
#endif

// A drawn out "eeeh" can lock the model into writing one letter for ever.
static bool stuck(const char * text) {
    int same = 0;
    for (const char * c = text; c[0] && c[1] && c[2]; c++) {
        same = c[0] == c[2] ? same + 1 : 0; // Arabic letters take two bytes
        if (same >= 16) return true;
    }
    return false;
}

extern "C" {

// Whether this phone's processor has the instructions the library is built
// for. Nothing else here may be called when it hasn't.
int hear_supported() {
#if defined(__aarch64__)
    const unsigned long has = getauxval(AT_HWCAP), needs = HWCAP_ASIMDDP | HWCAP_ASIMDHP | HWCAP_FPHP;
    return (has & needs) == needs;
#elif defined(__x86_64__)
    return __builtin_cpu_supports("avx2") && __builtin_cpu_supports("fma");
#else
    return 0;
#endif
}

void * hear_load(const char * model, int threads) {
    ggml_log_set([](ggml_log_level level, const char * text, void *) {
        if (level == GGML_LOG_LEVEL_ERROR) std::fputs(text, stderr);
    }, nullptr); // or it lists every matrix it lays out
    cohere_context_params p = cohere_context_default_params();
    p.n_threads = threads;
    p.use_gpu = false;
    p.verbosity = 0;
    return cohere_init_from_file(model, p);
}

void hear_free(void * ctx) {
    cohere_free(static_cast<cohere_context *>(ctx));
}

// 16 kHz mono speech, at most 35 seconds, as text to give to hear_free_string.
char * hear_pcm(void * ctx, const float * samples, int n, int max_tokens) {
    auto * c = static_cast<cohere_context *>(ctx);
    cohere_set_max_new_tokens(c, max_tokens);
    cohere_set_frequency_penalty(c, 0);
    char * text = cohere_transcribe(c, samples, n, "ar");
    if (text && stuck(text)) {
        std::free(text);
        cohere_set_frequency_penalty(c, 0.5f);
        text = cohere_transcribe(c, samples, n, "ar");
    }
    return text;
}

void hear_free_string(char * text) {
    std::free(text);
}
}
