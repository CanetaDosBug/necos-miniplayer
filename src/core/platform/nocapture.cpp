// Platforms or builds without audio capture: visualizers fall back to the simulated mode.
#include "audiocapture.h"

std::unique_ptr<AudioCapture> createAudioCapture() { return nullptr; }
