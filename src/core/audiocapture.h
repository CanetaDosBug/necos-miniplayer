#pragma once

#include <QString>
#include <atomic>
#include <memory>
#include <vector>

// Captures what is coming out of the speakers ("loopback"), as mono float samples.
// Linux: PulseAudio/PipeWire monitor source. Windows: WASAPI loopback.
class AudioCapture
{
public:
    virtual ~AudioCapture() = default;
    virtual bool open(QString *error) = 0;
    virtual int sampleRate() const = 0;
    // Blocks until `frames` samples were read (silence included). false = stream broke; reopen.
    virtual bool read(std::vector<float> &out, int frames, const std::atomic<bool> &stop) = 0;
    virtual QString sourceName() const = 0;
    // How loud the left and right sides of the last read() were (RMS). false = the source is mono.
    virtual bool sides(float *left, float *right) const
    {
        (void)left, (void)right;
        return false;
    }
};

std::unique_ptr<AudioCapture> createAudioCapture(); // nullptr when the platform has no capture
